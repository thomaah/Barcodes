// Created by thomaah under the Apache License, Version 2.0.

import CoreGraphics
import EANCore
import Foundation
import ImageIO
import Testing
import Vision
@testable import EANRendering

/// Reads barcodes with Apple's scanner, which knows nothing about this library.
private func scan(_ image: CGImage) throws -> Set<String> {
    let request = VNDetectBarcodesRequest()
    request.symbologies = [.ean8, .ean13]
    try VNImageRequestHandler(cgImage: image).perform([request])
    return Set((request.results ?? []).compactMap(\.payloadStringValue))
}

// Vision's barcode model can't start in the simulator, so scanning is tested on macOS and devices.
#if targetEnvironment(simulator)
private let canScan = false
#else
private let canScan = true
#endif

private func decodePNG(_ data: Data) throws -> CGImage {
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    #expect(CGImageSourceGetType(source) as String? == "public.png")
    return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
}

private func grayPixels(_ image: CGImage) throws -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: image.width * image.height)
    try pixels.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return pixels
}

// One number per first digit, so every L/G parity row is used.
private let ean13Numbers = (0...9).map { first in
    let body = "\(first)12345678906".prefix(12)
    return String(body) + String(try! EAN.checkDigit(for: String(body)))
}

@Suite(.serialized) struct RenderingTests {
    @Test(.enabled(if: canScan), arguments: ean13Numbers + ["96385074", "0000096385074", "0240111001255"])
    func scannerReadsExportedImage(number: String) throws {
        let image = try decodePNG(BarcodeExporter.png(for: [Barcode(number)]))
        #expect(try scan(image) == [number])
    }

    @Test func modulesAreExactPixels() throws {
        let pattern = try Barcode("4006381333931").pattern
        // 350 leaves a remainder, so the image should shrink to 3 pixels per module.
        let image = try BarcodeRenderer.image(for: pattern, pixelWidth: 350, pixelHeight: 4)
        #expect(image.width == 113 * 3)
        #expect(image.height == 4)

        let quiet = { (count: Int) in [Bool](repeating: false, count: count) }
        let row = (quiet(11) + pattern.modules + quiet(7)).flatMap { [UInt8](repeating: $0 ? 0 : 255, count: 3) }
        let pixels = try grayPixels(image)
        #expect(pixels == row + row + row + row)
    }

    @Test func tooNarrowThrows() throws {
        let pattern = try Barcode("4006381333931").pattern
        #expect(throws: RenderingError.tooSmall(minimumPixelWidth: 113)) {
            try BarcodeRenderer.image(for: pattern, pixelWidth: 112, pixelHeight: 50)
        }
    }

    @Test(.enabled(if: canScan)) func stackedImageHoldsBothBarcodes() throws {
        let barcodes = try #require(try ClassifiedInput("96385074").barcodes())
        let image = try decodePNG(BarcodeExporter.png(for: barcodes, label: "Bananas"))
        #expect(try scan(image) == ["96385074", "0000096385074"])
    }

    @Test(.enabled(if: canScan)) func longLabelAndPriceStillScan() throws {
        let price = try #require(Price(pence: 125))
        let barcode = Barcode(plu: try PLU("4011"), price: price)
        let label = String(repeating: "Fairtrade organic bananas ", count: 12)
        let image = try decodePNG(BarcodeExporter.png(for: [barcode], label: label, price: price))
        #expect(try scan(image) == ["0240111001255"])
    }

    @Test func barcodeCountIsChecked() throws {
        let barcode = try Barcode("96385074")
        #expect(throws: RenderingError.unsupportedBarcodeCount(0)) { try BarcodeExporter.png(for: []) }
        #expect(throws: RenderingError.unsupportedBarcodeCount(3)) {
            try BarcodeExporter.png(for: [barcode, barcode, barcode])
        }
    }
}
