// Created by thomaah under the Apache License, Version 2.0.

import Testing
@testable import EANCore

@Suite struct CheckDigitTests {
    @Test(arguments: [("9638507", 4), ("400638133393", 1), ("000009638507", 4), ("024011100125", 5)])
    func checkDigit(body: String, expected: Int) throws {
        #expect(try EAN.checkDigit(for: body) == expected)
    }

    @Test func validateReportsExpectedDigit() throws {
        let result = try EAN.validate("4006381333930")
        #expect(!result.isValid)
        #expect(result.expected == 1)
        #expect(result.found == 0)
    }

    @Test func wrongLengthsThrow() {
        #expect(throws: InputRejection.wrongLength(8)) { try EAN.checkDigit(for: "96385074") }
        #expect(throws: InputRejection.wrongLength(7)) { try EAN.validate("9638507") }
    }

    @Test(arguments: [("00125", 1), ("14685", 6), ("00000", 0)])
    func priceVerifier(price: String, expected: Int) throws {
        #expect(try EAN.priceVerifier(for: price) == expected)
    }
}

@Suite struct ClassificationTests {
    @Test func ean8GivesTwoBarcodes() throws {
        let input = try ClassifiedInput("96385074")
        #expect(input == .ean8(try Barcode("96385074")))
        #expect(input.barcodes()?.map(\.digits) == ["96385074", "0000096385074"])
        #expect(input.barcodes()?.map(\.symbology) == [.ean8, .ean13])
    }

    @Test func ean13() throws {
        let input = try ClassifiedInput("4006381333931")
        #expect(input == .ean13(try Barcode("4006381333931")))
        #expect(input.barcodes()?.map(\.digits) == ["4006381333931"])
    }

    @Test(arguments: ["0240110000000", "0240110000006"])
    func priceTemplate(text: String) throws {
        let input = try ClassifiedInput(text)
        #expect(input == .priceTemplate(try PLU("4011")))
        #expect(input.barcodes() == nil)
        #expect(input.barcodes(price: Price(pence: 125))?.map(\.digits) == ["0240111001255"])
    }

    @Test func fourDigitsAreAPLU() throws {
        #expect(try ClassifiedInput("0401") == .plu(try PLU("0401")))
    }

    @Test(arguments: [
        ("", InputRejection.empty),
        (" \n ", .empty),
        ("12345", .wrongLength(5)),
        ("4006381333930", .wrongCheckDigit(expected: 1, found: 0)),
        ("96385075", .wrongCheckDigit(expected: 4, found: 5)),
        // Neither 0 nor the correct digit, so not a template either.
        ("0240110000003", .wrongCheckDigit(expected: 6, found: 3)),
        ("9638-5074", .containsNonDigit("-")),
        ("9638507٤", .containsNonDigit("٤")),
        ("9638\n5074", .containsNonDigit("\n")),
    ])
    func rejections(text: String, reason: InputRejection) {
        #expect(throws: reason) { try ClassifiedInput(text) }
    }

    @Test(arguments: ["\n 4006381333931\t", "4 006381 333931", "4\u{00A0}006381\u{2009}333931"])
    func cleaning(text: String) throws {
        #expect(try ClassifiedInput(text) == .ean13(try Barcode("4006381333931")))
    }
}

@Suite struct PriceTests {
    @Test func limits() {
        #expect(Price(pence: 0) == nil)
        #expect(Price(pence: -1) == nil)
        #expect(Price(pence: 100_000) == nil)
        #expect(Price(pence: 5)?.formatted == "£0.05")
        #expect(Price(pence: 99_999)?.formatted == "£999.99")
    }

    @Test func everyPriceBuildsAValidBarcodeThatReadsBack() throws {
        let plu = try PLU("4011")
        for pence in Price.validPence {
            let barcode = Barcode(plu: plu, price: Price(pence: pence)!)
            let embedded = try #require(barcode.embeddedPrice)
            guard try EAN.validate(barcode.digits).isValid, embedded.isVerifierValid,
                  embedded.pence == pence, embedded.plu == plu
            else {
                Issue.record("Failed at \(pence)p: \(barcode.digits)")
                return
            }
        }
    }

    @Test func wrongVerifierIsFlaggedNotRejected() throws {
        // As 0240111001255, but with verifier 2 and the check digit recalculated.
        let body = "024011200125"
        let number = body + String(try EAN.checkDigit(for: body))
        guard case .ean13(let barcode) = try ClassifiedInput(number) else {
            Issue.record("Expected an EAN-13")
            return
        }
        let embedded = try #require(barcode.embeddedPrice)
        #expect(!embedded.isVerifierValid)
        #expect(embedded.expectedVerifier == 1)
        #expect(embedded.pence == 125)
    }

    @Test func otherBarcodesHaveNoEmbeddedPrice() throws {
        #expect(try Barcode("4006381333931").embeddedPrice == nil)
        #expect(try Barcode("96385074").embeddedPrice == nil)
    }
}

@Suite struct ModulePatternTests {
    @Test func sizesAndQuietZones() throws {
        let ean13 = try Barcode("4006381333931").pattern
        #expect(ean13.modules.count == 95)
        #expect([ean13.leadingQuietZone, ean13.trailingQuietZone] == [11, 7])
        #expect(ean13.text == "4 006381 333931")

        let ean8 = try Barcode("96385074").pattern
        #expect(ean8.modules.count == 67)
        #expect([ean8.leadingQuietZone, ean8.trailingQuietZone] == [7, 7])
        #expect(ean8.text == "9638 5074")
    }
}
