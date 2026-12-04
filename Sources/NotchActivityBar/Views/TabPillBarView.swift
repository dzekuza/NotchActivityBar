import SwiftUI

struct TabPillBarView: View {
    @Binding var selection: AppTab
    let counts: [AppTab: Int]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var mainTabs: [AppTab] {
        AppTab.allCases.filter { $0 != .settings }
    }

    var body: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(mainTabs) { tab in
                        let isSelected = selection == tab
                        Button {
                            selection = tab
                        } label: {
                            HStack(spacing: 5) {
                                Text(tab.rawValue)
                                    .font(.system(size: 13, weight: .medium))
                                if let count = counts[tab], count > 0 {
                                    Text("\(count)")
                                        .font(.system(size: 11, weight: .regular))
                                        .monospacedDigit()
                                        .foregroundStyle(isSelected ? Theme.secondaryText : Theme.inactiveTabCountText)
                                        .contentTransition(.numericText())
                                        .animation(Theme.Motion.springSnappy(reduceMotion: reduceMotion), value: count)
                                }
                            }
                            .foregroundStyle(isSelected ? Theme.primaryText : Theme.inactiveTabText)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(
                                isSelected ? Theme.inactiveTabBackground : Color.clear,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(Theme.cardBorderHover, lineWidth: 1)
                                }
                            }
                        }
                        .buttonStyle(PillButtonStyle())
                    }
                }
            }

            let isSettingsSelected = selection == .settings
            Button {
                selection = .settings
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSettingsSelected ? Theme.primaryText : Theme.inactiveTabText)
                    .frame(width: 30, height: 30)
                    .background(
                        isSettingsSelected ? Theme.inactiveTabBackground : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay {
                        if isSettingsSelected {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Theme.cardBorderHover, lineWidth: 1)
                        }
                    }
            }
            .buttonStyle(IconCircleButtonStyle())
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: selection)
    }
}
