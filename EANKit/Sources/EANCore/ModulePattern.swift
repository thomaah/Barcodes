// Created by thomaah under the Apache License, Version 2.0.

/// A barcode as a row of equal-width modules, where `true` is black.
public struct ModulePattern: Hashable, Sendable {
    /// The bars only, without the quiet zones: 95 modules for EAN-13, 67 for EAN-8.
    public let modules: [Bool]
    /// Blank modules required on the left.
    public let leadingQuietZone: Int
    /// Blank modules required on the right.
    public let trailingQuietZone: Int
    /// The digits, to show under the bars.
    public let text: String

    public var totalWidth: Int { leadingQuietZone + modules.count + trailingQuietZone }

    public init(_ barcode: Barcode) {
        let digits = barcode.digits.compactMap(\.wholeNumberValue)
        let left: [String]
        let right: ArraySlice<Int>

        switch barcode.symbology {
        case .ean13:
            // The first digit has no bars: it chooses L or G for the next six.
            left = zip(digits[1...6], Self.parity[digits[0]]).map { digit, set in
                set == "L" ? Self.lCodes[digit] : Self.gCodes[digit]
            }
            right = digits[7...12]
            (leadingQuietZone, trailingQuietZone) = (11, 7)
        case .ean8:
            left = digits[0...3].map { Self.lCodes[$0] }
            right = digits[4...7]
            (leadingQuietZone, trailingQuietZone) = (7, 7)
        }

        let bits = "101" + left.joined() + "01010" + right.map { Self.rCodes[$0] }.joined() + "101"
        modules = bits.map { $0 == "1" }
        text = barcode.formattedDigits
    }

    private static let lCodes = [
        "0001101", "0011001", "0010011", "0111101", "0100011",
        "0110001", "0101111", "0111011", "0110111", "0001011",
    ]
    private static let gCodes = [
        "0100111", "0110011", "0011011", "0100001", "0011101",
        "0111001", "0000101", "0010001", "0001001", "0010111",
    ]
    private static let rCodes = [
        "1110010", "1100110", "1101100", "1000010", "1011100",
        "1001110", "1010000", "1000100", "1001000", "1110100",
    ]
    private static let parity = [
        "LLLLLL", "LLGLGG", "LLGGLG", "LLGGGL", "LGLLGG",
        "LGGLLG", "LGGGLL", "LGLGLG", "LGLGGL", "LGGLGL",
    ]
}

extension Barcode {
    public var pattern: ModulePattern { ModulePattern(self) }
}
