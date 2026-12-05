import Foundation
import Observation

/// Streams 16kHz mono PCM audio to Gemini's Live (BidiGenerateContent) API over
/// a WebSocket and accumulates the input-audio transcript as it comes back.
///
/// Notes on the wire format (preview API; field names and models have shifted
/// before):
/// - The dedicated transcription model takes `responseModalities: ["TEXT"]`,
///   sends `interimInputTranscription` while the speaker is talking and
///   `inputTranscription` once a segment is final. Its sessions end after
///   about 10 minutes, so a long-lived session that closes is reopened.
/// - The conversational fallback MUST use `["AUDIO"]` (`["TEXT"]` closes the
///   connection with "Invalid Argument"). We never play the returned audio. It
///   needs `contextWindowCompression` and `sessionResumption` for long meetings.
@MainActor
@Observable
final class GeminiLiveTranscriber: NSObject, LiveTranscriber {
    var transcript: String { accumulator.text }
    private var accumulator = LiveTranscriptAccumulator()
    private(set) var isConnected = false
    private(set) var lastError: String? {
        didSet {
            if let lastError {
                onError?(lastError)
            }
        }
    }
    var onError: ((String) -> Void)?

    var logRawFrames = false

    private let apiKey: String
    private var model = GeminiLiveModel.transcribe
    private let languageCode: String

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var resumptionHandle: String?
    private var isReconnecting = false
    private var shouldStayConnected = false

    /// A connection that dies young was most likely refused (bad
    /// model/config/key); one that lived longer hit a session limit or a
    /// network blip and is simply reopened.
    private var socketOpenedAt = Date.distantPast
    private var hasReceivedServerMessage = false
    private var consecutiveFailedAttempts = 0
    private static let healthySessionAge: TimeInterval = 60
    private static let maxConsecutiveFailedAttempts = 3

    init(apiKey: String, languageCode: String = "") {
        self.apiKey = apiKey
        self.languageCode = languageCode
    }

    func connect() {
        shouldStayConnected = true
        openSocket()
    }

    func disconnect() {
        shouldStayConnected = false
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        urlSession = nil
        isConnected = false
    }

    func resetTranscript() {
        accumulator = LiveTranscriptAccumulator()
    }

    func send(pcmChunk: Data) {
        guard let webSocketTask else { return }
        // `realtimeInput.mediaChunks` was removed server-side (confirmed via a
        // close-code 1007 "media_chunks is deprecated. Use audio, video, or
        // text instead." rejection) — `audio` is the current field.
        let message: [String: Any] = [
            "realtimeInput": [
                "audio": ["mimeType": "audio/pcm;rate=16000", "data": pcmChunk.base64EncodedString()],
            ],
        ]
        sendJSON(message, over: webSocketTask)
    }

    private func openSocket() {
        guard let url = URL(string: "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=\(apiKey)") else {
            lastError = "Invalid Gemini Live URL"
            return
        }

        hasReceivedServerMessage = false
        socketOpenedAt = Date()
        let session = URLSession(configuration: .default)
        urlSession = session
        let task = session.webSocketTask(with: url)
        webSocketTask = task
        task.resume()

        NSLog("GeminiLiveTranscriber: opening socket, model=\(model.rawValue), attempt=\(consecutiveFailedAttempts + 1)")
        sendSetup()
        receiveNext()
        isConnected = true
        lastError = nil
    }

    private func sendSetup() {
        guard let webSocketTask else { return }
        let setupBody = model == .transcribe ? transcriptionSetup() : conversationalSetup()
        sendJSON(["setup": setupBody], over: webSocketTask)
    }

    private func transcriptionSetup() -> [String: Any] {
        [
            "model": model.rawValue,
            "generationConfig": ["responseModalities": ["TEXT"]],
            "inputAudioTranscription": ["languageCodes": languageCode.isEmpty ? [] : [languageCode]],
        ]
    }

    private func conversationalSetup() -> [String: Any] {
        var instruction = "You are a silent transcription engine for a live call. Do not respond conversationally, do not summarize, do not answer questions asked in the audio — only transcribe what is said, verbatim, as it happens."
        if !languageCode.isEmpty {
            instruction += " The speaker is primarily speaking \(languageCode) — transcribe in that language rather than translating."
        }

        var generationConfig: [String: Any] = ["responseModalities": ["AUDIO"]]
        if !languageCode.isEmpty {
            generationConfig["speechConfig"] = ["languageCode": languageCode]
        }

        var setupBody: [String: Any] = [
            "model": model.rawValue,
            "generationConfig": generationConfig,
            "inputAudioTranscription": [String: Any](),
            "contextWindowCompression": ["slidingWindow": [String: Any]()],
            "sessionResumption": [String: Any](),
            "systemInstruction": [
                "parts": [["text": instruction]],
            ],
        ]
        if let resumptionHandle {
            setupBody["sessionResumption"] = ["handle": resumptionHandle]
        }
        return setupBody
    }

    private func sendJSON(_ object: [String: Any], over task: URLSessionWebSocketTask) {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object),
              let string = String(data: data, encoding: .utf8)
        else { return }
        task.send(.string(string)) { [weak self] error in
            guard let error else { return }
            Task { @MainActor in
                self?.lastError = "send failed: \(error.localizedDescription)"
            }
        }
    }

    private func receiveNext() {
        guard let webSocketTask else { return }
        webSocketTask.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                let closeCode = webSocketTask.closeCode
                let closeReason = webSocketTask.closeReason.flatMap { String(data: $0, encoding: .utf8) }
                Task { @MainActor in
                    guard self.webSocketTask === webSocketTask else { return }
                    self.handleSocketFailure(error.localizedDescription, closeCode: closeCode, closeReason: closeReason)
                }
            case .success(let message):
                Task { @MainActor in
                    guard self.webSocketTask === webSocketTask else { return }
                    self.hasReceivedServerMessage = true
                    self.handle(message: message)
                    self.receiveNext()
                }
            }
        }
    }

    private func handleSocketFailure(_ description: String, closeCode: URLSessionWebSocketTask.CloseCode = .invalid, closeReason: String? = nil) {
        isConnected = false
        webSocketTask = nil
        urlSession = nil
        guard shouldStayConnected else { return }

        NSLog("GeminiLiveTranscriber: socket failure — \(description); closeCode=\(closeCode.rawValue) closeReason=\(closeReason ?? "nil"); everConnected=\(hasReceivedServerMessage); attempt=\(consecutiveFailedAttempts)")
        // The next session starts a new segment, so this guess is final.
        accumulator.settleInterim()

        if hasReceivedServerMessage, Date().timeIntervalSince(socketOpenedAt) >= Self.healthySessionAge {
            consecutiveFailedAttempts = 0
            reconnect()
            return
        }

        // An explicit close reason means the server told us exactly what was
        // wrong with our request, which will fail identically on every retry.
        if let closeReason, !closeReason.isEmpty {
            giveUpOnModel("Gemini Live rejected the connection: \(closeReason)")
            return
        }

        consecutiveFailedAttempts += 1
        if consecutiveFailedAttempts >= Self.maxConsecutiveFailedAttempts {
            giveUpOnModel("Gemini Live never accepted the connection (closeCode=\(closeCode.rawValue)) — check the API key and model access at aistudio.google.com.")
            return
        }
        reconnect()
    }

    private func giveUpOnModel(_ reason: String) {
        guard let fallback = model.fallback else {
            shouldStayConnected = false
            lastError = reason
            return
        }
        NSLog("GeminiLiveTranscriber: \(model.rawValue) unavailable (\(reason)) — trying \(fallback.rawValue)")
        model = fallback
        consecutiveFailedAttempts = 0
        reconnect()
    }

    private func reconnect() {
        guard shouldStayConnected, !isReconnecting else { return }
        isReconnecting = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            self.isReconnecting = false
            guard self.shouldStayConnected else { return }
            self.openSocket()
        }
    }

    private func handle(message: URLSessionWebSocketTask.Message) {
        let data: Data
        switch message {
        case .data(let raw): data = raw
        case .string(let text): data = Data(text.utf8)
        @unknown default: return
        }

        if logRawFrames, let text = String(data: data, encoding: .utf8) {
            NSLog("GeminiLiveTranscriber: raw frame — \(text)")
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        if let error = json["error"] as? [String: Any], let message = error["message"] as? String {
            webSocketTask?.cancel(with: .goingAway, reason: nil)
            webSocketTask = nil
            urlSession = nil
            isConnected = false
            giveUpOnModel(message)
            return
        }

        if let goAway = json["goAway"] as? [String: Any] {
            let timeLeft = goAway["timeLeft"] as? String ?? "unknown"
            NSLog("GeminiLiveTranscriber: server sent goAway, timeLeft=\(timeLeft) — reconnecting proactively")
            webSocketTask?.cancel(with: .goingAway, reason: nil)
            handleSocketFailure("server requested reconnect")
            return
        }

        if let update = json["sessionResumptionUpdate"] as? [String: Any],
           let handle = update["newHandle"] as? String,
           (update["resumable"] as? Bool) ?? true {
            resumptionHandle = handle
        }

        guard let serverContent = json["serverContent"] as? [String: Any] else { return }

        if let text = Self.text(of: "inputTranscription", in: serverContent) {
            if model == .transcribe {
                accumulator.appendSegment(text)
            } else {
                accumulator.appendDelta(text)
            }
        }
        if let guess = Self.text(of: "interimInputTranscription", in: serverContent) {
            accumulator.updateInterim(guess)
        }
    }

    private static func text(of key: String, in content: [String: Any]) -> String? {
        guard let transcription = content[key] as? [String: Any],
              let text = transcription["text"] as? String, !text.isEmpty
        else { return nil }
        return text
    }
}
