// Created by thomaah under the Apache License, Version 2.0.

import EANCore
import Foundation

public enum StoreError: Error, Hashable, Sendable {
    /// The App Group is missing from this target's entitlements.
    case appGroupUnavailable(String)
    /// The item isn't there, perhaps because the other process deleted it.
    case itemNotFound(key: String)
    /// A newer version of the library wrote the file. It is left untouched.
    case unsupportedVersion(Int)
    /// The file can't be understood. It is left untouched.
    case unreadableData
}

/// The saved items shared by the app and its extension.
///
/// Nothing is cached: each call reads the file, and each change is a locked read, edit and write,
/// so neither process can overwrite the other. There are no change notifications, so the app
/// should list items again when it returns to the foreground.
public struct SavedItemStore: Sendable {
    public enum View: Hashable, Sendable {
        case history
        case favourites
    }

    static let currentVersion = 1

    private let fileURL: URL
    private let lockURL: URL
    private let now: @Sendable () -> Date

    /// Opens the store in an App Group container, such as `group.com.example.barcodes`.
    public init(appGroup: String) throws {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroup
        ) else { throw StoreError.appGroupUnavailable(appGroup) }
        try self.init(directory: container.appending(path: "Library/Application Support/EANKit"))
    }

    /// Opens the store in any folder, creating it if needed. Useful for previews and tests.
    public init(directory: URL) throws {
        try self.init(directory: directory, now: { Date() })
    }

    init(directory: URL, now: @escaping @Sendable () -> Date) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appending(path: "items.json")
        lockURL = directory.appending(path: "items.lock")
        self.now = now
    }

    /// Items with the most recently used first.
    public func items(in view: View = .history) throws -> [SavedItem] {
        // Writes replace the file in one step, so reading needs no lock.
        let items = try load()
        return view == .history ? items : items.filter(\.isFavourite)
    }

    /// Call when a barcode is generated or selected. Adds the item, or moves an existing one
    /// to the top with its label and favourite flag kept.
    @discardableResult
    public func recordUse(of input: ClassifiedInput) throws -> SavedItem {
        try change { items in
            var item = SavedItem(input: input, lastUsed: now())
            if let index = items.firstIndex(where: { $0.key == item.key }) {
                let existing = items.remove(at: index)
                item.label = existing.label
                item.isFavourite = existing.isFavourite
            }
            // The array is kept in order of use, so a clock change can't misplace items.
            items.insert(item, at: 0)
            return item
        }
    }

    /// Sets the item's name. `nil` or blank text removes it.
    @discardableResult
    public func setLabel(_ label: String?, for key: SavedItem.ID) throws -> SavedItem {
        let trimmed = label?.trimmingCharacters(in: .whitespacesAndNewlines)
        return try update(key) { $0.label = trimmed?.isEmpty == false ? trimmed : nil }
    }

    @discardableResult
    public func setFavourite(_ isFavourite: Bool, for key: SavedItem.ID) throws -> SavedItem {
        try update(key) { $0.isFavourite = isFavourite }
    }

    /// Deletes the item. Does nothing if it has already gone.
    public func delete(_ key: SavedItem.ID) throws {
        try change { items in items.removeAll { $0.key == key } }
    }

    private func update(_ key: String, _ edit: (inout SavedItem) -> Void) throws -> SavedItem {
        try change { items in
            guard let index = items.firstIndex(where: { $0.key == key }) else {
                throw StoreError.itemNotFound(key: key)
            }
            edit(&items[index])
            return items[index]
        }
    }

    private func change<Result>(_ edit: (inout [SavedItem]) throws -> Result) throws -> Result {
        try withExclusiveLock(at: lockURL) {
            var items = try load()
            let result = try edit(&items)
            let data = try JSONEncoder().encode(Contents(version: Self.currentVersion, items: items))
            try data.write(to: fileURL, options: .atomic)
            return result
        }
    }

    private struct Contents: Codable {
        let version: Int
        let items: [SavedItem]
    }

    private struct VersionOnly: Decodable {
        let version: Int
    }

    private func load() throws -> [SavedItem] {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }

        let decoder = JSONDecoder()
        guard let version = try? decoder.decode(VersionOnly.self, from: data).version else {
            throw StoreError.unreadableData
        }
        // When the format changes, migrate older versions here.
        guard version == Self.currentVersion else { throw StoreError.unsupportedVersion(version) }
        guard let contents = try? decoder.decode(Contents.self, from: data) else {
            throw StoreError.unreadableData
        }
        return contents.items
    }
}
