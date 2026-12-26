// Created by thomaah under the Apache License, Version 2.0.

/// What some typed, shared or saved text turned out to be.
public enum ClassifiedInput: Hashable, Sendable {
    case plu(PLU)
    case priceTemplate(PLU)
    case ean13(Barcode)
    case ean8(Barcode)

    /// Cleans and classifies raw text. Every route into the app should use this.
    public init(_ rawText: String) throws(InputRejection) {
        let number = Self.clean(rawText)
        let digits = try asciiDigits(number)

        switch digits.count {
        case 4:
            self = .plu(PLU(unchecked: number))
        case 13:
            // Templates come first: one ending in 0 can fail the normal check digit test.
            if let plu = try Self.templatePLU(number, digits) {
                self = .priceTemplate(plu)
            } else {
                self = .ean13(try Barcode(number))
            }
        case 8:
            self = .ean8(try Barcode(number))
        default:
            throw .wrongLength(digits.count)
        }
    }

    /// The product that needs a price before barcodes can be made, if any.
    public var pluNeedingPrice: PLU? {
        switch self {
        case .plu(let plu), .priceTemplate(let plu): plu
        case .ean13, .ean8: nil
        }
    }

    /// The barcodes to show: two for an 8 digit code, otherwise one.
    /// Returns `nil` if a price is needed and none was given. A price is ignored for fixed barcodes.
    public func barcodes(price: Price? = nil) -> [Barcode]? {
        switch self {
        case .plu(let plu), .priceTemplate(let plu):
            price.map { [Barcode(plu: plu, price: $0)] }
        case .ean13(let barcode):
            [barcode]
        case .ean8(let barcode):
            [barcode, barcode.asEAN13]
        }
    }

    /// Trims surrounding whitespace and removes spaces inside the number, including the
    /// non-breaking kind found on web pages. A line break or tab inside is left in place,
    /// and so rejected, because it usually separates two different numbers.
    private static func clean(_ text: String) -> String {
        let trimmed = text.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed()
        return String(trimmed.filter { character in
            !character.unicodeScalars.allSatisfy { $0.properties.generalCategory == .spaceSeparator }
        })
    }

    private static func templatePLU(_ number: String, _ digits: [Int]) throws(InputRejection) -> PLU? {
        guard number.hasPrefix("02"), digits[6..<12].allSatisfy({ $0 == 0 }) else { return nil }
        let isCorrect = try EAN.validate(number).isValid
        return digits[12] == 0 || isCorrect ? PLU(unchecked: String(number.dropFirst(2).prefix(4))) : nil
    }
}
