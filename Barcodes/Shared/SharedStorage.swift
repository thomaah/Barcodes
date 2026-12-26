// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import Foundation

/// What the app and the extension share: EANKit's saved items and the last format choice.
struct SharedStorage {
    let store: SavedItemStore
    let defaults: UserDefaults

    /// Opens the App Group container. The group is set once, as `APP_GROUP_ID` in the build settings.
    static func appGroup() throws -> SharedStorage {
        let group = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? ""
        let store = try SavedItemStore(appGroup: group)
        return SharedStorage(store: store, defaults: UserDefaults(suiteName: group) ?? .standard)
    }

    var format: BarcodeFormat {
        get { defaults.string(forKey: "barcodeFormat").flatMap(BarcodeFormat.init) ?? .both }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "barcodeFormat") }
    }
}

/// Which barcodes to show for an 8 digit code.
enum BarcodeFormat: String, CaseIterable {
    case both, ean8, ean13

    var title: String {
        switch self {
        case .both: "Both"
        case .ean8: Symbology.ean8.title
        case .ean13: Symbology.ean13.title
        }
    }

    func includes(_ symbology: Symbology) -> Bool {
        switch self {
        case .both: true
        case .ean8: symbology == .ean8
        case .ean13: symbology == .ean13
        }
    }
}

extension Symbology {
    var title: String {
        switch self {
        case .ean8: "EAN-8"
        case .ean13: "EAN-13"
        }
    }
}

extension InputRejection {
    var message: String {
        switch self {
        case .empty:
            "Enter a barcode number or PLU."
        case .containsNonDigit(let character) where character.isWhitespace:
            "Use digits only. This has a line break or tab."
        case .containsNonDigit(let character):
            "Use digits only. This has “\(character)”."
        case .wrongLength(let count):
            "Needs 8 or 13 digits. This has \(count)."
        case .wrongCheckDigit(let expected, let found):
            "Check the number. The last digit should be \(expected), not \(found)."
        }
    }
}
