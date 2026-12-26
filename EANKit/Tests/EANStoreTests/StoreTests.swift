// Created by thomaah under the Apache License, Version 2.0.

import EANCore
import Foundation
import Testing
@testable import EANStore

@Suite final class StoreTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: "EANKit-\(UUID().uuidString)")
    private let ean13 = try! ClassifiedInput("4006381333931")
    private let ean8 = try! ClassifiedInput("96385074")
    private let plu = try! ClassifiedInput("4011")

    deinit { try? FileManager.default.removeItem(at: directory) }

    @Test func startsEmpty() throws {
        #expect(try SavedItemStore(directory: directory).items().isEmpty)
    }

    @Test func reuseMovesToTopAndKeepsDetails() throws {
        let store = try SavedItemStore(directory: directory)
        let first = try store.recordUse(of: ean13)
        try store.setLabel("  Pens ", for: first.key)
        try store.setFavourite(true, for: first.key)
        try store.recordUse(of: ean8)
        #expect(try store.items().map(\.key) == ["96385074", "4006381333931"])

        let again = try store.recordUse(of: ean13)
        #expect(again.label == "Pens")
        #expect(again.isFavourite)
        #expect(again.lastUsed >= first.lastUsed)
        #expect(try store.items().map(\.key) == ["4006381333931", "96385074"])
        #expect(try store.items(in: .favourites).map(\.key) == ["4006381333931"])
    }

    @Test func reuseGoesToTopEvenIfTheClockMovesBack() throws {
        let later = try SavedItemStore(directory: directory, now: { Date(timeIntervalSince1970: 2_000) })
        let earlier = try SavedItemStore(directory: directory, now: { Date(timeIntervalSince1970: 1_000) })
        try later.recordUse(of: ean13)
        try earlier.recordUse(of: ean8)
        #expect(try later.items().first?.key == "96385074")
    }

    @Test func templateAndPLUAreOnePricedProduct() throws {
        let store = try SavedItemStore(directory: directory)
        try store.recordUse(of: ClassifiedInput("0240110000000"))
        try store.recordUse(of: ClassifiedInput("0240110000006"))
        try store.recordUse(of: plu)
        let items = try store.items()
        #expect(items.map(\.key) == ["4011"])
        #expect(items.first?.kind == .pricedProduct)
        #expect(items.first?.input == plu)
    }

    @Test func blankLabelIsRemovedAndDeleteIsRepeatable() throws {
        let store = try SavedItemStore(directory: directory)
        let key = try store.recordUse(of: ean13).key
        try store.setLabel("Pens", for: key)
        #expect(try store.setLabel("  ", for: key).label == nil)
        try store.delete(key)
        try store.delete(key)
        #expect(try store.items().isEmpty)
        #expect(throws: StoreError.itemNotFound(key: key)) { try store.setFavourite(true, for: key) }
    }

    @Test func itemsSurviveReopening() throws {
        let item = try SavedItemStore(directory: directory).recordUse(of: ean8)
        #expect(try SavedItemStore(directory: directory).items() == [item])
    }

    /// Separate stores open the lock file separately, as the app and extension do.
    @Test func simultaneousWritersLoseNothing() async throws {
        let directory = directory
        try await withThrowingTaskGroup(of: Void.self) { group in
            for number in 0..<200 {
                group.addTask {
                    let key = String(1000 + number)
                    let store = try SavedItemStore(directory: directory)
                    try store.recordUse(of: ClassifiedInput(key))
                    try store.setLabel("Item \(key)", for: key)
                }
            }
            try await group.waitForAll()
        }
        let items = try SavedItemStore(directory: directory).items()
        #expect(items.count == 200)
        #expect(items.allSatisfy { $0.label == "Item \($0.key)" })
    }

    @Test(arguments: [
        (#"{"version":2,"somethingNew":true}"#, StoreError.unsupportedVersion(2)),
        ("not json", .unreadableData),
        (#"{"version":1,"items":[{"key":"123","isFavourite":false,"lastUsed":0}]}"#, .unreadableData),
    ])
    func unknownFilesAreLeftUntouched(contents: String, error: StoreError) throws {
        let store = try SavedItemStore(directory: directory)
        let file = directory.appending(path: "items.json")
        try Data(contents.utf8).write(to: file)
        #expect(throws: error) { try store.items() }
        #expect(throws: error) { try store.recordUse(of: ean8) }
        #expect(try Data(contentsOf: file) == Data(contents.utf8))
    }
}
