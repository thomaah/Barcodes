// Created by thomaah under the Apache License, Version 2.0.

import EANKit

/// A price typed on the keypad, in pence.
struct PriceEntry: Equatable {
    private(set) var pence = 0

    var price: Price? { Price(pence: pence) }
    var formatted: String { price?.formatted ?? "£0.00" }

    /// Adds `0` to `9`, or `00`. Ignored if the price would be too long.
    mutating func append(_ key: String) {
        guard let next = Int("\(pence)\(key)"), next <= Price.validPence.upperBound else { return }
        pence = next
    }

    mutating func delete() { pence /= 10 }
}
