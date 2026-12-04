import SwiftUI

enum ClipboardCategory: String, CaseIterable, Identifiable {
    case all = "All"
    case links = "Links"
    case text = "Text"

    var id: String { rawValue }

    func matches(_ item: ClipboardItem) -> Bool {
        switch self {
        case .all: return true
        case .links: return item.kind == .link
        case .text: return item.kind == .text
        }
    }
}

struct ClipboardTabView: View {
    let monitor: ClipboardMonitor
    var searchText: String = ""

    @State private var category: ClipboardCategory = .all
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var filteredItems: [ClipboardItem] {
        var result = monitor.items.filter { category.matches($0) }
        guard !searchText.isEmpty else { return result }
        result = result.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.subtitle.localizedCaseInsensitiveContains(searchText) ||
            ($0.linkPreviewTitle?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
        return result
    }

    private var isFiltering: Bool {
        !searchText.isEmpty || category != .all
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            categoryPicker
            HorizontalCardShelf(
                items: filteredItems,
                emptySystemImage: isFiltering ? "magnifyingglass" : "doc.on.clipboard",
                emptyTitle: isFiltering ? "No matches" : "Nothing copied yet",
                emptySubtitle: isFiltering ? "Try a different search" : "Items you copy will show up here"
            ) { item in
                ClipboardCardView(
                    item: item,
                    onCopy: { monitor.copy(item) },
                    onDelete: { monitor.delete(item) }
                )
            }
        }
    }

    private var categoryPicker: some View {
        HStack(spacing: 6) {
            ForEach(ClipboardCategory.allCases) { option in
                let isSelected = category == option
                Button {
                    withAnimation(Theme.Motion.springDefault(reduceMotion: reduceMotion)) {
                        category = option
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isSelected ? Theme.activeTabText : Theme.inactiveTabText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(isSelected ? Theme.activeTabBackground : Theme.inactiveTabBackground)
                        )
                }
                .buttonStyle(PillButtonStyle())
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
    }
}
