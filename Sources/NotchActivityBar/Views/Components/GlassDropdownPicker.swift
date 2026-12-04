import SwiftUI

/// Custom glass-styled dropdown picker replacing macOS's default blue-accented `NSPopUpButton`.
struct GlassDropdownPicker<SelectionValue: Hashable, OptionLabel: View>: View {
    struct Option: Identifiable {
        let id: SelectionValue
        let title: String
    }

    let title: String
    @Binding var selection: SelectionValue
    let options: [Option]
    @ViewBuilder let optionLabel: (Option) -> OptionLabel

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        title: String,
        selection: Binding<SelectionValue>,
        options: [Option],
        @ViewBuilder optionLabel: @escaping (Option) -> OptionLabel
    ) {
        self.title = title
        self._selection = selection
        self.options = options
        self.optionLabel = optionLabel
    }

    var body: some View {
        Menu {
            ForEach(options) { option in
                Button {
                    selection = option.id
                } label: {
                    HStack {
                        optionLabel(option)
                        if option.id == selection {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 8)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Theme.cardBackground,
                in: RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                    .strokeBorder(isHovering ? Theme.cardBorderHover : Theme.cardBorderDefault, lineWidth: 1)
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .buttonStyle(PillButtonStyle(pressedScale: 0.985))
        .onHover { isHovering = $0 }
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: isHovering)
    }
}

extension GlassDropdownPicker where OptionLabel == Text {
    init(
        title: String,
        selection: Binding<SelectionValue>,
        options: [Option]
    ) {
        self.init(title: title, selection: selection, options: options) { option in
            Text(option.title)
        }
    }
}
