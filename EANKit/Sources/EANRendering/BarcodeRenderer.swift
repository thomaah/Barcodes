// Created by thomaah under the Apache License, Version 2.0.

import CoreGraphics
import EANCore

public enum RenderingError: Error, Hashable, Sendable {
    /// The space is too narrow to give every module at least one pixel.
    case tooSmall(minimumPixelWidth: Int)
    /// An exported image holds one or two barcodes.
    case unsupportedBarcodeCount(Int)
    case imageCreationFailed
}

public enum BarcodeRenderer {
    /// Draws the bars, black on white, with quiet zones included.
    ///
    /// Sizes are in pixels, not points: multiply points by the display scale first. The image is
    /// the widest that fits `pixelWidth` with every module a whole number of pixels, so it is often
    /// a little narrower. Show it at its own size (`Image(decorative:scale:)`), never stretched.
    public static func image(
        for pattern: ModulePattern, pixelWidth: Int, pixelHeight: Int
    ) throws(RenderingError) -> CGImage {
        let moduleWidth = pixelWidth / pattern.totalWidth
        guard moduleWidth >= 1, pixelHeight >= 1 else {
            throw .tooSmall(minimumPixelWidth: pattern.totalWidth)
        }
        let context = try whiteCanvas(width: pattern.totalWidth * moduleWidth, height: pixelHeight)
        drawBars(pattern, in: context, x: 0, y: 0, moduleWidth: moduleWidth, height: pixelHeight)
        guard let image = context.makeImage() else { throw .imageCreationFailed }
        return image
    }

    static func whiteCanvas(width: Int, height: Int) throws(RenderingError) -> CGContext {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { throw .imageCreationFailed }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context
    }

    /// `x` is the left edge of the quiet zone, not of the first bar.
    static func drawBars(
        _ pattern: ModulePattern, in context: CGContext, x: Int, y: Int, moduleWidth: Int, height: Int
    ) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(false)
        context.setFillColor(gray: 0, alpha: 1)
        for (index, isBlack) in pattern.modules.enumerated() where isBlack {
            let left = x + (pattern.leadingQuietZone + index) * moduleWidth
            context.fill(CGRect(x: left, y: y, width: moduleWidth, height: height))
        }
    }
}
