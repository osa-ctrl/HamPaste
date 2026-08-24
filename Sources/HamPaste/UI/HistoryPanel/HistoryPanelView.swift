import SwiftUI

/// The bottom horizontal history ribbon — glass background, search field on
/// top, cards for each item. Selecting a card (click or ⌘1-9) hands the item
/// back to `HistoryPanelController` for pasting.
struct HistoryPanelView: View {
    let store: ClipboardStore
    let onSelect: (ClipboardItem) -> Void
    let onDismiss: () -> Void

    @State private var items: [ClipboardItem] = []
    @State private var searchText = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            searchField
            content
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(HamPastePalette.leather.opacity(0.25))
        )
        .onAppear {
            searchFocused = true
            reload()
        }
        .onChange(of: searchText) { _, _ in reload() }
        .onExitCommand { onDismiss() }
    }

    private var searchField: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(HamPastePalette.leather)
            TextField("Search clipboard history…", text: $searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
        }
        .padding(.horizontal, 8)
    }

    @ViewBuilder
    private var content: some View {
        if items.isEmpty {
            emptyState
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ClipboardItemCard(item: item, slotNumber: index < 9 ? index + 1 : nil)
                            .onTapGesture { onSelect(item) }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Mascot.sitting.image
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
            Text("Скопируй что-нибудь, чтобы начать")
                .foregroundStyle(HamPastePalette.leather)
        }
        .frame(maxWidth: .infinity, minHeight: 100)
    }

    private func reload() {
        items = (try? store.fetchAll(searchText: searchText)) ?? []
    }
}

private struct ClipboardItemCard: View {
    let item: ClipboardItem
    let slotNumber: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: item.type.symbolName)
                    .foregroundStyle(HamPastePalette.gold)
                Spacer()
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(HamPastePalette.blush)
                }
                if let slotNumber {
                    Text("⌘\(slotNumber)")
                        .font(.caption2.bold())
                        .foregroundStyle(HamPastePalette.leather)
                }
            }
            Text(item.previewText)
                .font(.callout)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(width: 160, height: 90, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
    }
}

private extension ClipboardItemType {
    var symbolName: String {
        switch self {
        case .text: "doc.text"
        case .richText: "doc.richtext"
        case .image: "photo"
        case .file: "doc"
        case .url: "link"
        }
    }
}
