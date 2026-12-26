// Created by thomaah under the Apache License, Version 2.0.

/// A four digit product number. Leading zeros matter, so it is kept as text.
public struct PLU: Hashable, Sendable {
    public let digits: String

    public init(_ digits: String) throws(InputRejection) {
        let count = try asciiDigits(digits).count
        guard count == 4 else { throw .wrongLength(count) }
        self.digits = digits
    }

    init(unchecked digits: String) {
        self.digits = digits
    }
}

/// A price from 1p to £999.99. Zero is refused because a zero-price barcode
/// is identical to a blank price template.
public struct Price: Hashable, Sendable {
    public static let validPence = 1...99_999

    public let pence: Int

    public init?(pence: Int) {
        guard Self.validPence.contains(pence) else { return nil }
        self.pence = pence
    }

    /// For example `£1.25`.
    public var formatted: String {
        "£\(pence / 100).\(zeroPadded(pence % 100, to: 2))"
    }

    var fiveDigits: String { zeroPadded(pence, to: 5) }
}
