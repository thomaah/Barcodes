// Created by thomaah under the Apache License, Version 2.0.

import EANCore
import Foundation

/// One entry in the shared collection. History and Favourites are two views of the same items.
public struct SavedItem: Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case fixedBarcode
        case pricedProduct
    }

    /// What to pass on when the item is tapped. A priced product is always `.plu`.
    public let input: ClassifiedInput
    public internal(set) var label: String?
    public internal(set) var isFavourite: Bool
    public internal(set) var lastUsed: Date

    /// The 8 or 13 digit number, or the PLU for a priced product.
    public var key: String { input.savedKey }
    public var kind: Kind { input.pluNeedingPrice == nil ? .fixedBarcode : .pricedProduct }
    public var id: String { key }

    init(input: ClassifiedInput, lastUsed: Date) {
        // A template and its PLU are the same product, so they share one form.
        self.input = input.pluNeedingPrice.map(ClassifiedInput.plu) ?? input
        self.isFavourite = false
        self.lastUsed = lastUsed
    }
}

extension ClassifiedInput {
    /// The key this input is saved under.
    public var savedKey: String {
        switch self {
        case .plu(let plu), .priceTemplate(let plu): plu.digits
        case .ean13(let barcode), .ean8(let barcode): barcode.digits
        }
    }
}

extension SavedItem: Codable {
    private enum CodingKeys: CodingKey {
        case key, kind, label, isFavourite, lastUsed
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let input: ClassifiedInput
        do {
            input = try ClassifiedInput(values.decode(String.self, forKey: .key))
        } catch let rejection as InputRejection {
            throw DecodingError.dataCorruptedError(
                forKey: .key, in: values, debugDescription: "Not a valid key: \(rejection)")
        }
        self.init(input: input, lastUsed: try values.decode(Date.self, forKey: .lastUsed))
        label = try values.decodeIfPresent(String.self, forKey: .label)
        isFavourite = try values.decode(Bool.self, forKey: .isFavourite)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(key, forKey: .key)
        try values.encode(kind, forKey: .kind)
        try values.encodeIfPresent(label, forKey: .label)
        try values.encode(isFavourite, forKey: .isFavourite)
        try values.encode(lastUsed, forKey: .lastUsed)
    }
}
