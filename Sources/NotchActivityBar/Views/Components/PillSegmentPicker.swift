import SwiftUI

/// A row of pills for choosing one of a few options.
struct PillSegmentPicker<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { option in
                let isSelected = selection == option
                Button {
                    selection = option
                } label: {
                    Text(label(option))
                        .font(Theme.Typography.pillLabel)
                        .foregroundStyle(isSelected ? Theme.activeTabText : Theme.inactiveTabText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(isSelected ? Theme.activeTabBackground : Theme.inactiveTabBackground)
                        )
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
