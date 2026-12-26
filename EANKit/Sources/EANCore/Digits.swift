// Created by thomaah under the Apache License, Version 2.0.

/// Parses ASCII digits only. `Character.isNumber` would also accept digits from other scripts.
func asciiDigits(_ text: String) throws(InputRejection) -> [Int] {
    guard !text.isEmpty else { throw .empty }
    var digits: [Int] = []
    for character in text {
        guard let ascii = character.asciiValue, (48...57).contains(ascii) else {
            throw .containsNonDigit(character)
        }
        digits.append(Int(ascii) - 48)
    }
    return digits
}

func zeroPadded(_ value: Int, to length: Int) -> String {
    let text = String(value)
    return String(repeating: "0", count: max(0, length - text.count)) + text
}
