// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import Foundation
import Observation

/// One code being worked on, from the moment it is accepted until its screen closes.
@Observable
final class CodeSession: Identifiable {
    let input: ClassifiedInput

    /// Set when the user taps Show barcode. Never saved.
    private(set) var price: Price?
    private(set) var isFavourite = false
    private(set) var storageFailed = false

    var name = "" {
        didSet {
            guard name != oldValue, !isLoading else { return }
            onEdit?()
            saveName()
        }
    }

    var format: BarcodeFormat {
        didSet {
            storage.format = format
            onEdit?()
        }
    }

    /// The price being typed. Kept here so that it outlives any change of layout.
    var entry = PriceEntry() {
        didSet { if entry != oldValue { onEdit?() } }
    }

    /// Called when the user changes anything, before it is saved.
    @ObservationIgnored var onEdit: (() -> Void)?
    /// Called after a change is saved, as the list may be on screen too.
    @ObservationIgnored var onSave: (() -> Void)?

    @ObservationIgnored private let storage: SharedStorage
    @ObservationIgnored private var isSaved = false
    @ObservationIgnored private var isLoading = false

    /// - Parameter wasSelected: `true` when a saved item was tapped, which counts as using it.
    ///   A newly typed PLU only counts once its barcode is shown.
    /// - Parameter isPreview: `true` when nobody asked for the item, so it doesn't count as used.
    init(input: ClassifiedInput, storage: SharedStorage, wasSelected: Bool = false, isPreview: Bool = false) {
        self.input = input
        self.storage = storage
        format = storage.format
        if !isPreview, wasSelected || input.pluNeedingPrice == nil {
            recordUse()
        } else {
            reload()
        }
    }

    /// `nil` while a price is still needed.
    var allBarcodes: [Barcode]? { input.barcodes(price: price) }

    var canChooseFormat: Bool { (allBarcodes?.count ?? 0) > 1 }

    var visibleBarcodes: [Barcode] {
        let barcodes = allBarcodes ?? []
        return canChooseFormat ? barcodes.filter { format.includes($0.symbology) } : barcodes
    }

    /// The number shown under the name.
    var number: String { allBarcodes?.first?.digits ?? "" }

    /// EANKit flags these rather than rejecting them, so the screen has to say so.
    var hasUnverifiedPrice: Bool {
        allBarcodes?.contains { $0.embeddedPrice?.isVerifierValid == false } ?? false
    }

    var shareItem: BarcodeShareItem {
        BarcodeShareItem(barcodes: visibleBarcodes, name: name, price: price)
    }

    func showBarcode(at price: Price) {
        let typedName = name
        self.price = price
        onEdit?()
        recordUse(keepingName: isSaved ? nil : typedName)
        onSave?()
    }

    func toggleFavourite() {
        onEdit?()
        attempt { apply(try storage.store.setFavourite(!isFavourite, for: input.savedKey)) }
        onSave?()
    }

    /// Picks up changes made by the other process.
    func reload() {
        attempt {
            if let item = try storage.store.items().first(where: { $0.key == input.savedKey }) {
                apply(item)
            }
        }
    }

    private func recordUse(keepingName typedName: String? = nil) {
        attempt {
            var item = try storage.store.recordUse(of: input)
            if let typedName, !typedName.isEmpty {
                item = try storage.store.setLabel(typedName, for: item.key)
            }
            apply(item)
        }
    }

    private func saveName() {
        // A new PLU has nothing to attach the name to until its barcode is shown.
        guard isSaved else { return }
        attempt { try storage.store.setLabel(name, for: input.savedKey) }
        onSave?()
    }

    private func apply(_ item: SavedItem) {
        isSaved = true
        isFavourite = item.isFavourite
        // The store trims names. Replacing the text mid-edit would swallow a typed space.
        let saved = item.label ?? ""
        if name.trimmingCharacters(in: .whitespacesAndNewlines) != saved {
            isLoading = true
            name = saved
            isLoading = false
        }
    }

    private func attempt(_ work: () throws -> Void) {
        do {
            try work()
            storageFailed = false
        } catch {
            storageFailed = true
        }
    }
}
