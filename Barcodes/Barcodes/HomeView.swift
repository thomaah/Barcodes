// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import SwiftUI

struct HomeView: View {
    @Bindable var model: HomeModel
    /// The item shown beside the list, which gets an outline.
    var selectedKey: String?
    /// Whether a code is over the whole of this screen.
    var isCovered = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.pane) private var pane
    @State private var listAccess = ListAccess()

    var body: some View {
        ScrollViewReader { scroller in
            itemList
                .onChange(of: pane.style) { old, _ in keepPlace(from: old, with: scroller) }
                .onChange(of: isCovered, initial: true) { listAccess.isHiddenFromVoiceOver = isCovered }
        }
        .background(Color.listBackground.ignoresSafeArea())
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.reload() }
        }
        .onReceive(NotificationCenter.default.publisher(for: ChangeSignal.received)) { _ in
            model.reload()
        }
    }

    /// Rows change height and may hold two items, so the same scroll offset would be another place.
    private func keepPlace(from oldStyle: ScreenStyle, with scroller: ScrollViewProxy) {
        // Row 0 is the header.
        let row = listAccess.topRow
        guard row > 0 else { return }
        let index = (row - 1) * Self.columnCount(for: oldStyle)
        guard model.items.indices.contains(index) else { return }
        let key = model.items[index - index % columnCount].key
        // Once the rows are in their new layout.
        Task { scroller.scrollTo(key, anchor: .top) }
    }

    private var itemList: some View {
        // A List, because swipe actions need one. The design's cards are drawn by the rows.
        List {
            header
                .background(ListFinder(access: listAccess))
                .plainRow(pane, top: pane.style == .phone ? 28 : pane.insets.top, bottom: 6)
            list
        }
        .listStyle(.plain)
        .listRowSpacing(8)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
    }

    private var columnCount: Int { Self.columnCount(for: pane.style) }
    private static func columnCount(for style: ScreenStyle) -> Int { style == .upright ? 2 : 1 }

    private var header: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text("Barcodes")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Color.mainText)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 10) {
                NumberEntry(screenID: "home", text: $model.text, onGenerate: model.generate)
                if let rejection = model.rejection {
                    ErrorText(message: rejection)
                }
            }

            SelectorBar(
                options: [(.history, "History"), (.favourites, "Favourites")],
                selection: $model.list, height: 44)
        }
    }

    @ViewBuilder private var list: some View {
        if let error = model.storageError {
            ErrorText(message: error)
                .plainRow(pane)
        } else if model.items.isEmpty {
            Text(model.list == .history ? "Codes you generate appear here." : "Tap a star to keep a code here.")
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
                .frame(maxWidth: .infinity)
                .plainRow(pane, top: 16)
        } else {
            ForEach(rows) { row in
                rowContent(row.items)
                        .plainRow(pane)
            }
        }
    }

    private struct Row: Identifiable {
        let items: [SavedItem]
        var id: String { items[0].key }
    }

    private var rows: [Row] {
        stride(from: 0, to: model.items.count, by: columnCount).map {
            Row(items: Array(model.items[$0..<min($0 + columnCount, model.items.count)]))
        }
    }

    // Deleting always takes two steps, as a deleted name can't be brought back.
    @ViewBuilder private func rowContent(_ items: [SavedItem]) -> some View {
        if columnCount == 1 {
            itemRow(items[0])
                .swipeActions(edge: .trailing, allowsFullSwipe: false) { deleteButton(items[0]) }
        } else {
            HStack(spacing: 12) {
                ForEach(items) { item in
                    // A swipe would act on both items in the row, so touch and hold instead.
                    itemRow(item)
                        .contentShape(.contextMenuPreview, .rect(cornerRadius: Metrics.corner))
                        .contextMenu { deleteButton(item) }
                }
                if items.count < columnCount { Color.clear }
            }
        }
    }

    private func itemRow(_ item: SavedItem) -> some View {
        SavedItemRow(
            item: item, isSelected: item.key == selectedKey,
            onOpen: { model.open(item) },
            onToggleFavourite: { model.toggleFavourite(item) })
    }

    private func deleteButton(_ item: SavedItem) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            withAnimation { model.delete(item) }
        }
    }
}

private extension View {
    /// Removes the list's own insets, separators and background.
    func plainRow(_ pane: Pane, top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        listRowInsets(EdgeInsets(
            top: top, leading: pane.insets.leading, bottom: bottom, trailing: pane.insets.trailing))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

private struct SavedItemRow: View {
    let item: SavedItem
    let isSelected: Bool
    let onOpen: () -> Void
    let onToggleFavourite: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName)
                        .font(.headline)
                        .foregroundStyle(Color.mainText)
                        .lineLimit(1)
                    Text(item.detail)
                        .font(.subheadline)
                        .foregroundStyle(Color.secondaryText)
                }
                .padding(.vertical, 10)
                .padding(.leading, 14)
                .frame(maxWidth: .infinity, minHeight: 63, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("row-\(item.key)")

            FavouriteButton(
                isFavourite: item.isFavourite, itemName: item.label ?? item.key,
                action: onToggleFavourite)
                .accessibilityIdentifier("star-\(item.key)")
                .padding(.trailing, 4)
        }
        .background(Color.card, in: .rect(cornerRadius: Metrics.corner))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: Metrics.corner)
                    .strokeBorder(Color.brandText, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension SavedItem {
    var displayName: String { label ?? "Unnamed item" }

    var detail: String {
        switch input {
        case .plu(let plu), .priceTemplate(let plu): "PLU \(plu.digits) · asks for price"
        case .ean8(let barcode): "EAN-8 and EAN-13 · \(barcode.digits)"
        case .ean13(let barcode): "EAN-13 · \(barcode.digits)"
        }
    }
}
