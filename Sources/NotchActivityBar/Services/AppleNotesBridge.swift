import AppKit
import Foundation
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "NotchActivityBar", category: "AppleNotes")

/// Pushes quick notes into Apple Notes over AppleScript.
///
/// Notes exposes no framework API, so scripting is the only supported way in.
/// Under the hardened runtime that needs both the
/// `com.apple.security.automation.apple-events` entitlement and
/// `NSAppleEventsUsageDescription` — without either, every call fails with
/// `errAEEventNotPermitted` and no consent alert is ever shown.
enum AppleNotesBridge {
    struct BridgeError: LocalizedError, Equatable {
        let message: String
        var errorDescription: String? { message }
    }

    static let notesBundleIdentifier = "com.apple.Notes"

    /// AppleScript's "not authorized to send Apple events" error.
    private static let notPermittedErrorNumber = -1743

    private static let notAuthorizedMessage =
        "Notch Activity Bar isn't allowed to control Notes. Enable it in System Settings › Privacy & Security › Automation."

    /// `NSAppleScript` is not thread-safe, so every execution is funnelled
    /// through one serial queue rather than run on the main thread — a cold
    /// launch of Notes can take seconds, and blocking the main thread for that
    /// would freeze the panel mid-hover.
    private static let queue = DispatchQueue(label: "com.rysardgvozdovic.NotchActivityBar.apple-notes")

    static var isNotesInstalled: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: notesBundleIdentifier) != nil
    }

    /// Creates a note in the default folder of the default account and returns
    /// its Notes id, which is what later edits are addressed by.
    static func createNote(text: String) async throws -> String {
        let source = """
        tell application "Notes"
            set theNote to make new note with properties {body:"\(escapedForAppleScript(htmlBody(from: text)))"}
            return id of theNote as text
        end tell
        """
        let id = try await execute(source)
        guard !id.isEmpty else { throw BridgeError(message: "Notes created the note but returned no identifier.") }
        return id
    }

    /// Rewrites an existing note's body. The note's title is whatever its first
    /// line says, so there is deliberately no separate `name` to keep in sync.
    static func updateNote(id: String, text: String) async throws {
        let source = """
        tell application "Notes"
            set body of note id "\(escapedForAppleScript(id))" to "\(escapedForAppleScript(htmlBody(from: text)))"
        end tell
        """
        _ = try await execute(source)
    }

    /// Reads the current Automation grant without side effects.
    /// `promptIfNeeded` is what actually surfaces the consent alert — pass it
    /// only from a user-initiated action.
    static func automationPermission(promptIfNeeded: Bool) -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: notesBundleIdentifier)
        guard let descriptor = target.aeDesc else { return OSStatus(procNotFound) }
        return AEDeterminePermissionToAutomateTarget(descriptor, typeWildCard, typeWildCard, promptIfNeeded)
    }

    static var isAuthorized: Bool {
        automationPermission(promptIfNeeded: false) == noErr
    }

    /// Sends a harmless scripting request so macOS records an Automation
    /// decision for Notes. As with mic/speech/camera (see `PermissionPrompt`),
    /// this accessory app has no key window for the consent alert to attach to,
    /// so the request is made while briefly promoted to a regular, active app.
    @MainActor
    static func requestAuthorization() async -> Bool {
        PermissionPrompt.activate()
        defer { PermissionPrompt.restore() }
        let status = await Task.detached(priority: .userInitiated) {
            automationPermission(promptIfNeeded: true)
        }.value
        return status == noErr
    }

    // MARK: - Script plumbing

    private static func execute(_ source: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    continuation.resume(returning: try runScript(source))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func runScript(_ source: String) throws -> String {
        guard let script = NSAppleScript(source: source) else {
            throw BridgeError(message: "Could not compile the Apple Notes script.")
        }
        var scriptError: NSDictionary?
        let result = script.executeAndReturnError(&scriptError)
        if let scriptError {
            let number = (scriptError["NSAppleScriptErrorNumber"] as? NSNumber)?.intValue ?? 0
            let message = scriptError["NSAppleScriptErrorMessage"] as? String ?? "Apple Notes rejected the request."
            log.error("Apple Notes script failed (\(number)): \(message, privacy: .public)")
            throw BridgeError(message: number == notPermittedErrorNumber ? notAuthorizedMessage : message)
        }
        return result.stringValue ?? ""
    }

    /// Notes stores note bodies as HTML and derives the note's title from the
    /// first line, so plain text is mapped one line to one `<div>`.
    private static func htmlBody(from text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
        return lines.map { "<div>\(escapedForHTML($0))</div>" }.joined()
    }

    private static func escapedForHTML(_ text: String) -> String {
        guard !text.isEmpty else { return "<br>" }
        return text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// The body is interpolated into an AppleScript string literal, so the two
    /// characters that can terminate or escape one have to be neutralised —
    /// and any stray line break, which AppleScript won't accept inside a
    /// literal at all.
    private static func escapedForAppleScript(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")
    }
}
