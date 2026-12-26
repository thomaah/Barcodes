// Created by thomaah under the Apache License, Version 2.0.

import CoreGraphics
import CoreText
import EANCore
import Foundation
import ImageIO

public enum BarcodeExporter {
    /// A PNG that can be scanned and identified on its own: the bars and quiet zones, with the
    /// label, digits and price drawn clear of them.
    ///
    /// - Parameters:
    ///   - barcodes: One barcode, or two to stack (an 8 digit code as EAN-8 and EAN-13).
    ///   - price: Pass this for priced products, so an old image isn't reused by mistake.
    ///   - moduleWidth: Pixels per module. The default makes an EAN-13 about 1,450 pixels wide.
    public static func png(
        for barcodes: [Barcode], label: String? = nil, price: Price? = nil, moduleWidth: Int = 12
    ) throws(RenderingError) -> Data {
        guard (1...2).contains(barcodes.count) else { throw .unsupportedBarcodeCount(barcodes.count) }
        guard moduleWidth >= 1 else { throw .tooSmall(minimumPixelWidth: 1) }

        let patterns = barcodes.map(\.pattern)
        let padding = 4 * moduleWidth
        let gap = 3 * moduleWidth
        let barHeight = 60 * moduleWidth
        let contentWidth = patterns.map(\.totalWidth).max()! * moduleWidth

        // Everything in the image, top to bottom.
        var rows: [Row] = []
        if let label = label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty {
            rows += TextLine.wrapped(label, size: 8 * moduleWidth, width: contentWidth).map(Row.text)
        }
        for pattern in patterns {
            rows.append(.bars(pattern))
            rows.append(.text(TextLine(pattern.text, font: digitFont(size: 9 * moduleWidth))))
        }
        if let price {
            rows.append(.text(TextLine(price.formatted, font: boldFont(size: 12 * moduleWidth))))
        }

        let heights = rows.map { row in
            switch row {
            case .bars: barHeight
            case .text(let line): line.height
            }
        }
        let height = heights.reduce(0, +) + gap * (rows.count - 1) + 2 * padding
        let width = contentWidth + 2 * padding
        let context = try BarcodeRenderer.whiteCanvas(width: width, height: height)

        // Core Graphics measures up from the bottom, so start at the top and move down.
        var y = height - padding
        for (row, rowHeight) in zip(rows, heights) {
            y -= rowHeight
            switch row {
            case .bars(let pattern):
                let x = (width - pattern.totalWidth * moduleWidth) / 2
                BarcodeRenderer.drawBars(
                    pattern, in: context, x: x, y: y, moduleWidth: moduleWidth, height: barHeight)
            case .text(let line):
                line.draw(in: context, centredIn: width, bottom: y)
            }
            y -= gap
        }

        guard let image = context.makeImage() else { throw .imageCreationFailed }
        return try pngData(image)
    }

    private enum Row {
        case bars(ModulePattern)
        case text(TextLine)
    }

    private static func pngData(_ image: CGImage) throws(RenderingError) -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else {
            throw .imageCreationFailed
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw .imageCreationFailed }
        return data as Data
    }
}

private func digitFont(size: Int) -> CTFont {
    CTFontCreateWithName("Menlo" as CFString, CGFloat(size), nil)
}

private func boldFont(size: Int) -> CTFont {
    CTFontCreateUIFontForLanguage(.emphasizedSystem, CGFloat(size), nil)
        ?? CTFontCreateWithName("Helvetica-Bold" as CFString, CGFloat(size), nil)
}

private struct TextLine {
    private let line: CTLine
    private let width: CGFloat
    private let descent: CGFloat
    let height: Int

    init(_ text: String, font: CTFont) {
        self.init(CTLineCreateWithAttributedString(Self.attributed(text, font: font)))
    }

    private init(_ line: CTLine) {
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
        self.line = line
        self.descent = descent
        height = Int((ascent + descent).rounded(.up))
    }

    /// Splits text into at most three lines, ending the last with an ellipsis if there is more.
    static func wrapped(_ text: String, size: Int, width: Int) -> [TextLine] {
        let maximumLines = 3
        let font = boldFont(size: size)
        let string = attributed(text, font: font)
        let length = CFAttributedStringGetLength(string)
        let typesetter = CTTypesetterCreateWithAttributedString(string)
        var lines: [TextLine] = []
        var start = 0
        while start < length {
            if lines.count == maximumLines - 1 {
                let rest = CTTypesetterCreateLine(typesetter, CFRange(location: start, length: length - start))
                let ellipsis = CTLineCreateWithAttributedString(attributed("…", font: font))
                lines.append(TextLine(CTLineCreateTruncatedLine(rest, Double(width), .end, ellipsis) ?? rest))
                break
            }
            let count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, Double(width)))
            lines.append(TextLine(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count))))
            start += count
        }
        return lines
    }

    func draw(in context: CGContext, centredIn canvasWidth: Int, bottom: Int) {
        context.textPosition = CGPoint(x: (CGFloat(canvasWidth) - width) / 2, y: CGFloat(bottom) + descent)
        CTLineDraw(line, context)
    }

    private static func attributed(_ text: String, font: CTFont) -> CFAttributedString {
        let attributes = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: CGColor(gray: 0, alpha: 1),
        ] as CFDictionary
        return CFAttributedStringCreate(nil, text as CFString, attributes)
    }
}
