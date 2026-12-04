import SwiftUI

/// Shared horizontal card shelf used across Clipboard, Screenshots, Meetings, and Notes.
/// Handles empty-state presentation, horizontal scrolling, bounce behavior, fixed shelf height,
/// and reduced-motion-aware collection transitions.
struct HorizontalCardShelf<Item: Identifiable & Equatable, Card: View>: View {
    let items: [Item]
    let emptySystemImage: String
    let emptyTitle: String
    let emptySubtitle: String
    @ViewBuilder let card: (Item) -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if items.isEmpty {
                EmptyStateView(
                    systemImage: emptySystemImage,
                    title: emptyTitle,
                    subtitle: emptySubtitle
                )
                .frame(width: Theme.expandedWidth)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { item in
                            card(item)
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity))
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .scrollIndicators(.never)
                .transition(.opacity)
            }
        }
        .animation(Theme.Motion.springSnappy(reduceMotion: reduceMotion), value: items)
        .frame(height: Theme.cardShelfHeight)
    }
}
