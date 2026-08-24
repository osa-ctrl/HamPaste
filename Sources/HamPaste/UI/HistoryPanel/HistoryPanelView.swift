import SwiftUI

/// The bottom horizontal history ribbon — glass background, board tabs,
/// search field, cards for each item. Selecting a card (click or ⌘1-9)
/// hands the item back to `HistoryPanelController` for pasting.
struct HistoryPanelView: View {
    let store: ClipboardStore
    let session: PanelSession
    let onSelect: (ClipboardItem) -> Void
    let onDismiss: () -> Void
    /// Fired the moment a card starts being dragged, so the controller can
    /// slide the panel out of the drop target's way.
    let onDragStart: () -> Void

    @State private var items: [ClipboardItem] = []
    @State private var boards: [Board] = []
    @State private var selectedBoardID: UUID?
    @State private var searchText = ""
    @State private var hoveredItemID: ClipboardItem.ID?
    @State private var showingNewBoardPopover = false
    @State private var emptyStateAppeared = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: HamPasteMetrics.Spacing.sm) {
            boardTabs
            searchField
            content
        }
        .padding(HamPasteMetrics.Spacing.md)
        // Fill the whole panel before painting the material, so the glass
        // shape covers every pixel the window occupies. Sized to the content
        // instead, it left bare window around the edges — which on a
        // borderless panel showed up as dark banding rather than as nothing.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.panel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.panel, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.45), HamPastePalette.hairline],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .onAppear {
            searchFocused = true
            loadBoards()
            reload()
        }
        // The hosting view is built once and kept, so `onAppear` fires only on
        // the very first open — every open after that arrives as a new token.
        .onChange(of: session.openToken) { _, _ in
            searchText = ""
            selectedBoardID = nil
            searchFocused = true
            loadBoards()
            reload()
        }
        .onChange(of: searchText) { _, _ in reload() }
        .onChange(of: selectedBoardID) { _, _ in reload() }
        .onExitCommand { onDismiss() }
    }

    private var boardTabs: some View {
        HStack(spacing: HamPasteMetrics.Spacing.xs + 2) {
            BoardTab(title: "Clipboard", color: HamPastePalette.leather, isSelected: selectedBoardID == nil) {
                selectedBoardID = nil
            }
            ForEach(boards) { board in
                BoardTab(title: board.name, color: board.color, isSelected: selectedBoardID == board.id) {
                    selectedBoardID = board.id
                }
                .contextMenu {
                    Button("Delete Board", role: .destructive) { deleteBoard(board) }
                }
            }
            Button {
                showingNewBoardPopover = true
            } label: {
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(HamPastePalette.leather.opacity(0.6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New board")
            .popover(isPresented: $showingNewBoardPopover) {
                NewBoardPopover { name, colorTag in
                    createBoard(name: name, colorTag: colorTag)
                }
            }
            Spacer()
        }
    }

    private var searchField: some View {
        HStack(spacing: HamPasteMetrics.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(HamPastePalette.leather)
                .accessibilityHidden(true)
            TextField("Search clipboard history…", text: $searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .accessibilityLabel("Search clipboard history")
        }
        .padding(.horizontal, HamPasteMetrics.Spacing.md)
        .padding(.vertical, HamPasteMetrics.Spacing.xs + 2)
        .background(
            HamPastePalette.subtleSurface,
            in: RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.input, style: .continuous)
        )
    }

    @ViewBuilder
    private var content: some View {
        if items.isEmpty {
            emptyState
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ClipboardItemCard(
                            item: item,
                            slotNumber: index < 9 ? index + 1 : nil,
                            isFocused: hoveredItemID == item.id
                        )
                        .onHover { hovering in hoveredItemID = hovering ? item.id : nil }
                        // Drag and click coexist: SwiftUI only promotes the
                        // gesture to a drag once the pointer passes its
                        // movement threshold, so a plain click still falls
                        // through to `onTapGesture` and pastes as before.
                        .onDrag {
                            onDragStart()
                            return item.dragItemProvider()
                        }
                        .onTapGesture { onSelect(item) }
                        .contextMenu { boardMenu(for: item) }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    @ViewBuilder
    private func boardMenu(for item: ClipboardItem) -> some View {
        if item.boardID != nil {
            Button("Remove from Board") { setBoard(item, boardID: nil) }
        }
        if !boards.isEmpty {
            Menu("Move to Board") {
                ForEach(boards) { board in
                    Button(board.name) { setBoard(item, boardID: board.id) }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Mascot.sitting.image
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .scaleEffect(emptyStateAppeared ? 1 : 0.85)
                .opacity(emptyStateAppeared ? 1 : 0)
                .accessibilityHidden(true)
            Text("Скопируй что-нибудь, чтобы начать")
                .foregroundStyle(HamPastePalette.leatherText)
        }
        .frame(maxWidth: .infinity, minHeight: 100)
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                emptyStateAppeared = true
            }
        }
    }

    private func reload() {
        items = (try? store.fetchAll(searchText: searchText, boardID: selectedBoardID)) ?? []
    }

    private func loadBoards() {
        boards = (try? store.fetchBoards()) ?? []
    }

    private func createBoard(name: String, colorTag: String) {
        guard let board = try? store.createBoard(name: name, colorTag: colorTag) else { return }
        boards.append(board)
        selectedBoardID = board.id
    }

    private func deleteBoard(_ board: Board) {
        try? store.deleteBoard(id: board.id)
        boards.removeAll { $0.id == board.id }
        if selectedBoardID == board.id {
            selectedBoardID = nil
        }
        reload()
    }

    private func setBoard(_ item: ClipboardItem, boardID: UUID?) {
        try? store.setBoard(itemID: item.id, boardID: boardID)
        reload()
    }
}

private struct BoardTab: View {
    let title: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(title).font(.system(size: 12, weight: .medium))
            }
            .padding(.horizontal, HamPasteMetrics.Spacing.sm + 2)
            .padding(.vertical, HamPasteMetrics.Spacing.xs)
            .foregroundStyle(isSelected ? HamPastePalette.espresso : HamPastePalette.leatherText)
            .background(
                isSelected ? HamPastePalette.subtleSurface : Color.clear,
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct NewBoardPopover: View {
    let onCreate: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var colorTag = Board.colorTags[0]

    var body: some View {
        VStack(alignment: .leading, spacing: HamPasteMetrics.Spacing.md) {
            Text("New Board").font(.headline)
            TextField("Board name", text: $name)
                .textFieldStyle(.roundedBorder)
            HStack(spacing: HamPasteMetrics.Spacing.sm) {
                ForEach(Board.colorTags, id: \.self) { tag in
                    Circle()
                        .fill(Board.color(forTag: tag))
                        .frame(width: 20, height: 20)
                        .overlay(
                            Circle().strokeBorder(Color.primary, lineWidth: colorTag == tag ? 2 : 0)
                        )
                        .onTapGesture { colorTag = tag }
                        .accessibilityLabel("\(tag) color")
                        .accessibilityAddTraits(colorTag == tag ? [.isButton, .isSelected] : .isButton)
                }
            }
            Button("Create") {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                onCreate(trimmed, colorTag)
                dismiss()
            }
            .buttonStyle(.pillPrimary)
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(HamPasteMetrics.Spacing.lg)
        .frame(width: 220)
    }
}

private struct ClipboardItemCard: View {
    let item: ClipboardItem
    let slotNumber: Int?
    let isFocused: Bool

    private var source: AppSourceInfo? {
        AppSourceCatalog.info(forBundleID: item.sourceAppBundleID)
    }

    /// Falls back to the brand palette when the source app is unknown or no
    /// longer installed, so a card never loses its header.
    private var accent: Color {
        source?.accent ?? HamPastePalette.leather
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            preview
                .padding(.horizontal, HamPasteMetrics.Spacing.md)
                .padding(.top, HamPasteMetrics.Spacing.sm)
            Spacer(minLength: 0)
            footer
                .padding(.horizontal, HamPasteMetrics.Spacing.md)
                .padding(.bottom, HamPasteMetrics.Spacing.sm)
        }
        .frame(width: 190, height: 190, alignment: .topLeading)
        .background(HamPastePalette.cardSurface)
        // The header strip runs edge to edge, so the card has to clip its
        // content — an unclipped rectangle would square off the rounded top
        // corners it sits in.
        .clipShape(RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.card, style: .continuous)
                .strokeBorder(isFocused ? Color.accentColor : HamPastePalette.hairline, lineWidth: isFocused ? 2 : 1)
        )
        .scaleEffect(isFocused ? 1.02 : 1)
        .animation(.easeOut(duration: 0.15), value: isFocused)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(slotNumber != nil ? "Double-tap, or press Command \(slotNumber!), to paste" : "Double-tap to paste")
        .accessibilityAddTraits(.isButton)
    }

    /// Tinted strip naming where the item came from. The app's own colour is
    /// kept to a wash behind it rather than a solid fill — a row of cards from
    /// several apps would otherwise read as a stack of competing banners.
    ///
    /// The solid accent lives in the rule *under* the header rather than as an
    /// edge stripe: a vertical stripe runs into the card's corner radius, which
    /// clips it to a taper and looks like a rendering mistake. A full-width
    /// underline sits clear of both corners and stays a clean, unbroken line.
    private var header: some View {
        HStack(spacing: HamPasteMetrics.Spacing.sm) {
            if let source {
                Image(nsImage: source.icon)
                    .resizable()
                    .frame(width: 26, height: 26)
                Text(source.name)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            } else {
                Image(systemName: item.type.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 26, height: 26)
                Text(item.type.label)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9))
            }
            if let slotNumber {
                Text("⌘\(slotNumber)")
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.55), in: Capsule())
            }
        }
        .foregroundStyle(HamPastePalette.espresso)
        .padding(.horizontal, HamPasteMetrics.Spacing.md)
        .padding(.vertical, HamPasteMetrics.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(0.16))
        .overlay(alignment: .bottom) {
            Rectangle().fill(accent).frame(height: 2)
        }
    }

    @ViewBuilder
    private var preview: some View {
        if item.type == .image, let thumbnail = ImageThumbnailCache.thumbnail(for: item) {
            Image(nsImage: thumbnail)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: HamPasteMetrics.Radius.small, style: .continuous)
                        .strokeBorder(.black.opacity(0.1))
                )
        } else {
            Text(item.previewText)
                .font(.callout)
                .lineLimit(5)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var footer: some View {
        HStack {
            Text(item.lastUsedAt, format: .relative(presentation: .named))
            Spacer()
            if item.type == .image {
                Text(ByteCountFormatter.string(fromByteCount: Int64(item.sizeBytes), countStyle: .file))
            } else {
                Text("\(item.previewText.count) characters")
            }
        }
        .font(.system(size: 9))
        .foregroundStyle(.secondary)
    }

    private var accessibilityLabel: String {
        guard let source else { return item.previewText }
        return "\(item.previewText), from \(source.name)"
    }

    private var accessibilityValue: String {
        var parts: [String] = []
        if item.isPinned { parts.append("Pinned") }
        parts.append(item.lastUsedAt.formatted(.relative(presentation: .named)))
        return parts.joined(separator: ", ")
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

    /// Header text when the source app can't be resolved — the card still
    /// says *what* it holds rather than showing an empty strip.
    var label: String {
        switch self {
        case .text: "Text"
        case .richText: "Rich Text"
        case .image: "Image"
        case .file: "File"
        case .url: "Link"
        }
    }
}
