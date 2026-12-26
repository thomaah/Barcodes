// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import Observation

@Observable
final class HomeModel {
    var text = "" {
        didSet { if text != oldValue { rejection = nil } }
    }
    private(set) var rejection: String?

    var list: SavedItemStore.View = .history {
        didSet { reload() }
    }
    private(set) var items: [SavedItem] = []
    private(set) var storageError: String?

    /// The code the user opened, if any. In one column it covers the home screen.
    var session: CodeSession? {
        didSet {
            if session == nil {
                previous = nil
                keepsPreview = false
                // A closed item starts again if it is previewed, without the price typed before.
                if preview === oldValue { preview = nil }
            }
            reload()
        }
    }

    /// Shown beside the list when nothing has been opened: the most recent History item.
    /// Using it in any way opens it.
    private(set) var preview: CodeSession?

    /// What to show beside the list.
    var sessionBesideList: CodeSession? { session ?? preview }

    /// The barcode to go back to if price entry is cancelled beside the list.
    @ObservationIgnored private var previous: (session: CodeSession, wasOpened: Bool)?
    /// Set when going back to a preview, which may no longer be the most recent item.
    @ObservationIgnored private var keepsPreview = false

    @ObservationIgnored private let storage: Result<SharedStorage, any Error>

    init(storage: Result<SharedStorage, any Error>) {
        self.storage = storage
        reload()
    }

    func generate() {
        do {
            let input = try ClassifiedInput(text)
            show(CodeSession(input: input, storage: try storage.get()))
            text = ""
        } catch let reason as InputRejection {
            rejection = reason.message
        } catch {
            storageError = Self.message(for: error)
        }
    }

    func open(_ item: SavedItem) {
        withStorage { show(CodeSession(input: item.input, storage: $0, wasSelected: true)) }
    }

    /// Marks a preview as opened, so that it stays on screen if the phone is folded.
    func openIfPreview(_ shown: CodeSession) {
        if session == nil, shown === preview { session = shown }
    }

    /// Cancels price entry beside the list, going back to the barcode that was there before.
    func cancelBesideList() {
        let previous = previous
        session = nil
        guard let previous else { return }
        if previous.wasOpened {
            session = previous.session
        } else {
            preview = previous.session
            keepsPreview = true
        }
    }

    private func show(_ new: CodeSession) {
        if new.allBarcodes != nil {
            previous = nil
        } else if let current = sessionBesideList, current.allBarcodes != nil {
            previous = (current, session != nil)
        }
        observe(new)
        session = new
    }

    private func observe(_ session: CodeSession) {
        session.onEdit = { [weak self, weak session] in
            if let self, let session { openIfPreview(session) }
        }
        session.onSave = { [weak self] in self?.reload() }
    }

    func toggleFavourite(_ item: SavedItem) {
        withStorage { try $0.store.setFavourite(!item.isFavourite, for: item.key) }
        guard storageError == nil else { return }
        if session?.input.savedKey == item.key { session?.reload() }
        reload()
    }

    /// Removes the item from both History and Favourites.
    func delete(_ item: SavedItem) {
        withStorage { try $0.store.delete(item.key) }
        guard storageError == nil else { return }
        if previous?.session.input.savedKey == item.key { previous = nil }
        if preview?.input.savedKey == item.key { keepsPreview = false }
        if session?.input.savedKey == item.key { session = nil } else { reload() }
    }

    /// Nothing is cached in EANKit, so this also picks up what the extension saved.
    func reload() {
        withStorage {
            let history = try $0.store.items()
            items = list == .history ? history : history.filter(\.isFavourite)
            updatePreview(from: history, storage: $0)
        }
    }

    private func updatePreview(from history: [SavedItem], storage: SharedStorage) {
        // An opened preview is the session now, and carries on as that.
        guard session == nil else { return }
        if let preview, keepsPreview || preview.input.savedKey == history.first?.key {
            preview.reload()
        } else {
            preview = history.first.map { CodeSession(input: $0.input, storage: storage, isPreview: true) }
            if let preview { observe(preview) }
        }
    }

    private func withStorage(_ work: (SharedStorage) throws -> Void) {
        do {
            try work(storage.get())
            storageError = nil
        } catch {
            storageError = Self.message(for: error)
        }
    }

    private static func message(for error: any Error) -> String {
        switch error {
        case StoreError.unsupportedVersion:
            "Your saved items were made by a newer version of this app. Update it to see them."
        default:
            "Your saved items couldn’t be opened."
        }
    }
}
