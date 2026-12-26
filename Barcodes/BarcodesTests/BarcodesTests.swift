// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import Foundation
import ImageIO
import SwiftUI
import Testing
@testable import Barcodes

/// Storage in its own temporary folder, deleted afterwards.
@MainActor
final class Sandbox {
    let directory = FileManager.default.temporaryDirectory.appending(path: "Barcodes-\(UUID().uuidString)")
    let suite = "tests-\(UUID().uuidString)"
    let storage: SharedStorage

    init() throws {
        storage = SharedStorage(
            store: try SavedItemStore(directory: directory), defaults: UserDefaults(suiteName: suite)!)
    }

    func home() -> HomeModel { HomeModel(storage: .success(storage)) }

    func session(_ text: String, wasSelected: Bool = false) throws -> CodeSession {
        CodeSession(input: try ClassifiedInput(text), storage: storage, wasSelected: wasSelected)
    }

    func keys(_ view: SavedItemStore.View = .history) throws -> [String] {
        try storage.store.items(in: view).map(\.key)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }
}

@MainActor @Suite struct PriceEntryTests {
    private func entry(_ keys: String...) -> PriceEntry {
        var entry = PriceEntry()
        keys.forEach { entry.append($0) }
        return entry
    }

    @Test func startsAtZeroWithNoUsablePrice() {
        #expect(PriceEntry().formatted == "£0.00")
        #expect(PriceEntry().price == nil)
        #expect(entry("0", "00").pence == 0)
    }

    @Test func entersPence() {
        #expect(entry("1", "2", "5").formatted == "£1.25")
        #expect(entry("1", "00").formatted == "£1.00")
    }

    @Test func stopsAtFiveDigits() {
        #expect(entry("9", "9", "9", "9", "9", "9").pence == 99_999)
        // 00 is ignored whole, not half added.
        #expect(entry("1", "2", "3", "4", "00").pence == 1_234)
    }

    @Test func deletes() {
        var entry = entry("1", "2")
        entry.delete()
        #expect(entry.pence == 1)
        entry.delete()
        entry.delete()
        #expect(entry.pence == 0)
    }
}

@MainActor @Suite struct CodeSessionTests {
    let sandbox = try! Sandbox()

    @Test func ean8ShowsTheRightSetForEachFormat() throws {
        let session = try sandbox.session("96385074")
        #expect(session.canChooseFormat)
        #expect(session.format == .both)
        #expect(session.visibleBarcodes.map(\.digits) == ["96385074", "0000096385074"])
        session.format = .ean8
        #expect(session.visibleBarcodes.map(\.digits) == ["96385074"])
        session.format = .ean13
        #expect(session.visibleBarcodes.map(\.digits) == ["0000096385074"])
    }

    @Test func formatIsRememberedButOnlyAffectsEightDigits() throws {
        try sandbox.session("96385074").format = .ean8
        #expect(try sandbox.session("40567815").format == .ean8)
        let ean13 = try sandbox.session("4006381333931")
        #expect(!ean13.canChooseFormat)
        #expect(ean13.visibleBarcodes.map(\.digits) == ["4006381333931"])
    }

    @Test(arguments: ["4011", "0240110000000"])
    func pricedItem(text: String) throws {
        let session = try sandbox.session(text)
        #expect(session.allBarcodes == nil)
        session.showBarcode(at: try #require(Price(pence: 125)))
        #expect(session.number == "0240111001255")
        #expect(!session.canChooseFormat)
        #expect(try sandbox.keys() == ["4011"])
        #expect(try sandbox.session("4011").price == nil)
    }

    @Test func cancelledNewPLUIsNotSaved() throws {
        try sandbox.session("4011").name = "Bananas"
        #expect(try sandbox.keys().isEmpty)
    }

    @Test func nameTypedBeforeThePriceIsKept() throws {
        let session = try sandbox.session("4011")
        session.name = "Bananas"
        session.showBarcode(at: try #require(Price(pence: 125)))
        #expect(session.name == "Bananas")
        #expect(try sandbox.session("4011").name == "Bananas")
    }

    @Test func nameIsSavedOnEachEditWithoutDisturbingTyping() throws {
        let session = try sandbox.session("4006381333931")
        session.name = "Red "
        #expect(session.name == "Red ")
        #expect(try sandbox.storage.store.items().first?.label == "Red")
        session.name = "Red pens"
        #expect(try sandbox.storage.store.items().first?.label == "Red pens")
        session.name = ""
        #expect(try sandbox.storage.store.items().first?.label == nil)
    }

    @Test func reloadPicksUpTheOtherProcess() throws {
        let session = try sandbox.session("96385074")
        try sandbox.storage.store.setLabel("Milk", for: "96385074")
        try sandbox.storage.store.setFavourite(true, for: "96385074")
        session.reload()
        #expect(session.name == "Milk")
        #expect(session.isFavourite)
    }

    @Test func wrongPriceVerifierIsFlagged() throws {
        let body = "024011200125"
        let number = body + String(try EAN.checkDigit(for: body))
        #expect(try sandbox.session(number).hasUnverifiedPrice)
        #expect(try !sandbox.session("0240111001255").hasUnverifiedPrice)
        #expect(try !sandbox.session("4006381333931").hasUnverifiedPrice)
    }
}

@MainActor @Suite struct SharingTests {
    let sandbox = try! Sandbox()

    private func height(_ item: BarcodeShareItem) throws -> Int {
        let source = try #require(CGImageSourceCreateWithData(try item.png() as CFData, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil)).height
    }

    @Test func imageMatchesWhatIsShowing() throws {
        let session = try sandbox.session("96385074")
        #expect(session.shareItem.barcodes == session.visibleBarcodes)
        let both = try height(session.shareItem)
        session.format = .ean8
        #expect(session.shareItem.barcodes.map(\.digits) == ["96385074"])
        #expect(try height(session.shareItem) < both)
    }

    @Test func unnamedImageHasNoTitle() throws {
        let session = try sandbox.session("4006381333931")
        let plain = try BarcodeExporter.png(for: session.visibleBarcodes)
        #expect(try session.shareItem.png() == plain)
        session.name = "Pens"
        #expect(try session.shareItem.png() == BarcodeExporter.png(for: session.visibleBarcodes, label: "Pens"))
    }

    @Test func pricedImageIncludesThePrice() throws {
        let session = try sandbox.session("4011")
        let price = try #require(Price(pence: 125))
        session.showBarcode(at: price)
        #expect(try session.shareItem.png() == BarcodeExporter.png(for: session.visibleBarcodes, price: price))
    }
}

@MainActor @Suite struct HomeModelTests {
    let sandbox = try! Sandbox()

    @Test func rejectionKeepsTheTextAndClearsOnEdit() throws {
        let model = sandbox.home()
        model.text = "9638507"
        model.generate()
        #expect(model.rejection == "Needs 8 or 13 digits. This has 7.")
        #expect(model.text == "9638507")
        #expect(model.session == nil)
        #expect(try sandbox.keys().isEmpty)
        model.text = "96385074"
        #expect(model.rejection == nil)
    }

    @Test func reopeningMovesToTheTopWithoutADuplicate() throws {
        let model = sandbox.home()
        for text in ["96385074", "4011", "4006381333931"] {
            model.text = text
            model.generate()
            model.session?.showBarcodeIfPriced()
            model.session = nil
        }
        #expect(model.items.map(\.key) == ["4006381333931", "4011", "96385074"])
        model.open(try #require(model.items.last))
        model.session = nil
        #expect(model.items.map(\.key) == ["96385074", "4006381333931", "4011"])
        // A priced item moves as soon as it is tapped, even if the price is then cancelled.
        model.open(try #require(model.items.last))
        model.session = nil
        #expect(model.items.map(\.key) == ["4011", "96385074", "4006381333931"])
    }

    @Test func starChangesOnlyTheFlag() throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("96385074"))
        try sandbox.storage.store.recordUse(of: ClassifiedInput("4011"))
        let model = sandbox.home()
        model.toggleFavourite(model.items[1])
        #expect(model.items.map(\.key) == ["4011", "96385074"])
        #expect(model.items.map(\.isFavourite) == [false, true])
        model.list = .favourites
        #expect(model.items.map(\.key) == ["96385074"])
        model.toggleFavourite(model.items[0])
        #expect(model.items.isEmpty)
    }

    @Test func deleteRemovesTheItemEverywhere() throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("96385074"))
        try sandbox.storage.store.setFavourite(true, for: "96385074")
        try sandbox.storage.store.recordUse(of: ClassifiedInput("4011"))
        let model = sandbox.home()
        model.list = .favourites
        model.delete(model.items[0])
        #expect(model.items.isEmpty)
        #expect(try sandbox.keys() == ["4011"])
    }

    @Test func unreadableStoreIsReported() throws {
        try Data("not json".utf8).write(to: sandbox.directory.appending(path: "items.json"))
        let model = sandbox.home()
        #expect(model.storageError != nil)
        // The barcode still works, with a warning that it isn't saved.
        model.text = "96385074"
        model.generate()
        #expect(model.session?.visibleBarcodes.count == 2)
        #expect(model.session?.storageFailed == true)
    }

    @Test func rowDetails() throws {
        let expected = [
            "96385074": "EAN-8 and EAN-13 · 96385074",
            "4006381333931": "EAN-13 · 4006381333931",
            "4011": "PLU 4011 · asks for price",
        ]
        for (key, detail) in expected {
            let item = try sandbox.storage.store.recordUse(of: ClassifiedInput(key))
            #expect(item.detail == detail)
            #expect(item.displayName == "Unnamed item")
        }
    }

    // MARK: Beside the list, in landscape

    @Test func previewIsTheMostRecentItemAndDoesNotCountAsUse() throws {
        let model = sandbox.home()
        #expect(model.sessionBesideList == nil)
        for text in ["96385074", "4006381333931"] { try sandbox.storage.store.recordUse(of: ClassifiedInput(text)) }
        let before = try sandbox.storage.store.items()
        model.reload()
        #expect(model.session == nil)
        #expect(model.sessionBesideList?.number == "4006381333931")
        let shown = model.sessionBesideList
        model.list = .favourites
        #expect(model.sessionBesideList === shown)
        #expect(try sandbox.storage.store.items() == before)
    }

    @Test func usingThePreviewOpensTheSameSession() throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("4011"))
        let model = sandbox.home()
        let preview = try #require(model.preview)
        preview.entry.append("5")
        #expect(model.session === preview)
        // Closing it forgets the digits.
        model.session = nil
        #expect(model.preview !== preview)
        #expect(model.preview?.entry.pence == 0)
    }

    @Test func reloadingThePreviewDoesNotOpenIt() throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("96385074"))
        let model = sandbox.home()
        try sandbox.storage.store.setLabel("Milk", for: "96385074")
        model.reload()
        #expect(model.preview?.name == "Milk")
        #expect(model.session == nil)
    }

    @Test func cancellingPriceEntryGoesBackToTheBarcode() throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("4011"))
        try sandbox.storage.store.recordUse(of: ClassifiedInput("96385074"))
        let model = sandbox.home()
        let preview = model.preview
        // Back to a preview, which is still not something the user opened.
        model.open(try #require(model.items.last))
        model.cancelBesideList()
        #expect(model.session == nil)
        #expect(model.sessionBesideList === preview)
        // Back to an opened barcode, even by way of a second priced item.
        model.text = "4006381333931"
        model.generate()
        let opened = model.session
        for text in ["4011", "4012"] {
            model.text = text
            model.generate()
        }
        model.cancelBesideList()
        #expect(model.session === opened)
    }

    @Test func deletingTheOpenItemClosesIt() throws {
        for text in ["4006381333931", "96385074"] { try sandbox.storage.store.recordUse(of: ClassifiedInput(text)) }
        let model = sandbox.home()
        model.open(model.items[0])
        model.delete(model.items[0])
        #expect(model.session == nil)
        #expect(model.sessionBesideList?.number == "4006381333931")
    }

    @Test func listAndOpenItemStayInStep() throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("96385074"))
        let model = sandbox.home()
        model.open(model.items[0])
        model.session?.name = "Milk"
        #expect(model.items[0].label == "Milk")
        model.session?.toggleFavourite()
        #expect(model.items[0].isFavourite)
        model.toggleFavourite(model.items[0])
        #expect(model.session?.isFavourite == false)
    }

    @Test func appGroupIsAvailable() throws {
        _ = try SharedStorage.appGroup()
    }
}

@MainActor @Suite struct ScreenGeometryTests {
    private func screen(
        _ width: CGFloat, _ height: CGFloat, regular: Bool, _ insets: EdgeInsets = EdgeInsets(), division: CGRect? = nil
    ) -> ScreenGeometry {
        ScreenGeometry(
            isRegularWidth: regular,
            size: CGSize(width: width - insets.leading - insets.trailing, height: height - insets.top - insets.bottom),
            safeArea: insets, division: division)
    }

    private let outer = EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84)

    @Test func stylesFollowSizeClassAndShape() {
        #expect(screen(402, 874, regular: false, EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)).style == .phone)
        #expect(screen(466, 678, regular: false, outer).style == .outer)
        #expect(screen(669, 951, regular: true).style == .upright)
        #expect(screen(951, 669, regular: true).style == .landscape)
    }

    @Test func keyboardDoesNotChangeTheStyle() {
        let keyboard = EdgeInsets(top: 60, leading: 0, bottom: 420, trailing: 0)
        #expect(screen(669, 951, regular: true, keyboard).style == .upright)
    }

    @Test func otherIPhonesKeepTheirMargins() {
        let phone = screen(402, 874, regular: false, EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0))
        #expect(phone.fullPane(top: 62) == Pane())
    }

    @Test func outerMarginsCountTheSystemInsets() {
        let insets = screen(466, 678, regular: false, outer).fullPane(top: 0).insets
        #expect(insets == EdgeInsets(top: 16, leading: 20, bottom: 0, trailing: 0))
    }

    @Test func landscapeColumnsAreEqualAndCentredOnTheFold() {
        let screen = screen(951, 669, regular: true)
        #expect(screen.foldMiddle == 475.5)
        #expect(screen.leadingPane.insets.trailing == 20)
        #expect(screen.trailingPane.insets.leading == 20)
        #expect(screen.leadingPane.insets.leading == screen.trailingPane.insets.trailing)
    }

    @Test func systemFoldIsUsed() {
        let insets = EdgeInsets(top: 0, leading: 0, bottom: 20, trailing: 84)
        let landscape = screen(951, 669, regular: true, insets, division: CGRect(x: 445, y: 0, width: 60, height: 649))
        #expect(landscape.fold == 445...505)
        #expect(landscape.trailingPane.insets.trailing == 0)
        // Upright, positions are global: the safe area starts 60 down.
        let top = EdgeInsets(top: 60, leading: 0, bottom: 34, trailing: 0)
        #expect(screen(669, 951, regular: true, top).fullPane(top: 60).fold == 455.5...495.5)
    }

    @Test func onlyWideDisplaysTurn() {
        #expect(OrientationDelegate.orientations(for: CGSize(width: 440, height: 956)) == .portrait)
        #expect(OrientationDelegate.orientations(for: CGSize(width: 466, height: 678)) == .portrait)
        #expect(OrientationDelegate.orientations(for: CGSize(width: 951, height: 669)).contains(.landscape))
        #expect(OrientationDelegate.orientations(for: CGSize(width: 669, height: 951)).contains(.landscape))
    }
}

/// The real screens in a window, resized as folding the phone would.
@MainActor @Suite(.serialized) final class FoldingTests {
    private let sandbox = try! Sandbox()
    private let window: UIWindow

    init() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
    }

    deinit { MainActor.assumeIsolated { window.isHidden = true } }

    private func show(_ model: HomeModel) async throws {
        window.rootViewController = UIHostingController(rootView: RootView(model: model))
        window.isHidden = false
        try await resize(to: CGSize(width: 402, height: 874), regular: false)
    }

    private func resize(to size: CGSize, regular: Bool) async throws {
        window.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        window.frame = CGRect(origin: .zero, size: size)
        try await settle()
    }

    private func settle() async throws {
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(600))
    }

    private func list(in view: UIView? = nil) -> UICollectionView? {
        let view = view ?? window
        return view as? UICollectionView ?? view.subviews.lazy.compactMap { self.list(in: $0) }.first
    }

    @Test func homeIsHiddenFromVoiceOverOnlyWhenCovered() async throws {
        try sandbox.storage.store.recordUse(of: ClassifiedInput("96385074"))
        let model = sandbox.home()
        try await show(model)
        let list = try #require(list())
        #expect(!list.accessibilityElementsHidden)
        model.open(model.items[0])
        try await settle()
        #expect(list.accessibilityElementsHidden)
        try await resize(to: CGSize(width: 951, height: 669), regular: true)
        #expect(!list.accessibilityElementsHidden)
    }

    @Test func listKeepsItsPlace() async throws {
        for plu in 4000..<4040 { try sandbox.storage.store.recordUse(of: ClassifiedInput(String(plu))) }
        try await show(sandbox.home())
        let list = try #require(list())
        // Row 0 is the header, so row 20 starts with item 19.
        list.scrollToItem(at: IndexPath(row: 20, section: 0), at: .top, animated: false)
        try await settle()
        try await resize(to: CGSize(width: 669, height: 951), regular: true)
        #expect(list.numberOfItems(inSection: 0) == 21)
        let upright = try #require(list.indexPathsForVisibleItems.min()?.row)
        #expect((8...10).contains(upright), "Row \(upright)")
        try await resize(to: CGSize(width: 951, height: 669), regular: true)
        let landscape = try #require(list.indexPathsForVisibleItems.min()?.row)
        #expect((15...20).contains(landscape), "Row \(landscape)")
    }
}

private extension CodeSession {
    func showBarcodeIfPriced() {
        if allBarcodes == nil { showBarcode(at: Price(pence: 125)!) }
    }
}
