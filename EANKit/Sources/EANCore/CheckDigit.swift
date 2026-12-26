// Created by thomaah under the Apache License, Version 2.0.

/// The outcome of checking a complete 8 or 13 digit number.
public struct CheckDigitResult: Hashable, Sendable {
    public let expected: Int
    public let found: Int
    public var isValid: Bool { expected == found }
}

public enum EAN {
    /// The check digit for the first 7 digits of an EAN-8 or the first 12 of an EAN-13.
    public static func checkDigit(for body: String) throws(InputRejection) -> Int {
        let digits = try asciiDigits(body)
        guard digits.count == 7 || digits.count == 12 else { throw .wrongLength(digits.count) }
        return checkDigit(digits)
    }

    /// Checks a complete 8 or 13 digit number. Throws only if it isn't 8 or 13 digits.
    public static func validate(_ number: String) throws(InputRejection) -> CheckDigitResult {
        let digits = try asciiDigits(number)
        guard digits.count == 8 || digits.count == 13 else { throw .wrongLength(digits.count) }
        return CheckDigitResult(expected: checkDigit(Array(digits.dropLast())), found: digits[digits.count - 1])
    }

    /// The GS1 UK verifier for five price digits, such as `00125` for £1.25.
    public static func priceVerifier(for priceDigits: String) throws(InputRejection) -> Int {
        let digits = try asciiDigits(priceDigits)
        guard digits.count == 5 else { throw .wrongLength(digits.count) }

        let twoMinus = [0, 2, 4, 6, 8, 9, 1, 3, 5, 7]
        let fivePlus = [0, 5, 1, 6, 2, 7, 3, 8, 4, 9]
        let fiveMinus = [0, 5, 9, 4, 8, 3, 7, 2, 6, 1]
        let sum = fivePlus[digits[0]] + twoMinus[digits[1]] + fiveMinus[digits[2]]
            + fivePlus[digits[3]] + twoMinus[digits[4]]
        // fiveMinus holds each of 0...9 exactly once, so the lookup always succeeds.
        return fiveMinus.firstIndex(of: (10 - sum % 10) % 10)!
    }

    private static func checkDigit(_ body: [Int]) -> Int {
        let sum = body.reversed().enumerated().reduce(0) { total, item in
            total + item.element * (item.offset.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - sum % 10) % 10
    }
}
