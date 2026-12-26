// Created by thomaah under the Apache License, Version 2.0.

public enum Symbology: Hashable, Sendable {
    case ean8
    case ean13
}

/// A complete number with a correct check digit. An invalid `Barcode` can't be created.
public struct Barcode: Hashable, Sendable {
    public let digits: String
    public let symbology: Symbology

    public init(_ digits: String) throws(InputRejection) {
        let check = try EAN.validate(digits)
        guard check.isValid else { throw .wrongCheckDigit(expected: check.expected, found: check.found) }
        self.init(unchecked: digits)
    }

    /// Builds the GS1 UK `02` barcode for a product at a price.
    public init(plu: PLU, price: Price) {
        // The parts are already validated, so neither calculation can throw.
        let verifier = try! EAN.priceVerifier(for: price.fiveDigits)
        let body = "02\(plu.digits)\(verifier)\(price.fiveDigits)"
        self.init(unchecked: body + String(try! EAN.checkDigit(for: body)))
    }

    private init(unchecked digits: String) {
        self.digits = digits
        symbology = digits.count == 8 ? .ean8 : .ean13
    }

    /// An EAN-8 as an EAN-13 with five leading zeros. An EAN-13 is returned unchanged.
    public var asEAN13: Barcode {
        // Leading zeros add nothing to the weighted sum, so the check digit still holds.
        symbology == .ean13 ? self : Barcode(unchecked: "00000" + digits)
    }

    /// Digits spaced as they are usually printed: `9638 5074` or `4 006381 333931`.
    public var formattedDigits: String {
        switch symbology {
        case .ean8: "\(digits.prefix(4)) \(digits.suffix(4))"
        case .ean13: "\(digits.prefix(1)) \(digits.dropFirst().prefix(6)) \(digits.suffix(6))"
        }
    }

    /// The price fields if this is an `02` barcode, otherwise `nil`.
    public var embeddedPrice: EmbeddedPrice? {
        guard symbology == .ean13, digits.hasPrefix("02") else { return nil }
        let values = digits.compactMap(\.wholeNumberValue)
        let priceDigits = String(digits.dropFirst(7).prefix(5))
        return EmbeddedPrice(
            plu: PLU(unchecked: String(digits.dropFirst(2).prefix(4))),
            pence: Int(priceDigits)!,
            verifier: values[6],
            expectedVerifier: try! EAN.priceVerifier(for: priceDigits)
        )
    }
}

/// What an `02` barcode says when read with the GS1 UK price layout.
public struct EmbeddedPrice: Hashable, Sendable {
    public let plu: PLU
    /// Zero is possible here, because the number may have come from elsewhere.
    public let pence: Int
    public let verifier: Int
    public let expectedVerifier: Int

    /// `false` means the screen should warn: the number may be mistyped, or the
    /// retailer may use its own `02` layout, in which case the price is meaningless.
    public var isVerifierValid: Bool { verifier == expectedVerifier }
}
