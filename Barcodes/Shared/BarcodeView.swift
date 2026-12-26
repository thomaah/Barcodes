// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import SwiftUI

struct BarcodeView: View {
    @Bindable var session: CodeSession
    let onDone: (() -> Void)?
    @Environment(\.pane) private var pane

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if let onDone { BarTextButton(title: "Done", action: onDone) }
                Spacer()
                FavouriteButton(
                    isFavourite: session.isFavourite,
                    itemName: session.name.isEmpty ? session.number : session.name,
                    action: session.toggleFavourite)
            }
            .padding(.bottom, 8)

            ItemNameField(name: $session.name)
            Text(session.number)
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(Color.secondaryText)
                .padding(.top, 12)
                .accessibilityIdentifier("number")
            if let price = session.price {
                Text(price.formatted)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.mainText)
                    .padding(.top, 24)
                    .accessibilityIdentifier("price")
            }
            messages

            GeometryReader { space in
                if let halves = halves(of: space) {
                    barcodes(in: halves, width: space.size.width)
                } else {
                    stackedBarcodes(in: space.size)
                }
            }
            .padding(.vertical, 8)

            VStack(spacing: 12) {
                if session.canChooseFormat {
                    SelectorBar(
                        options: BarcodeFormat.allCases.map { ($0, $0.title) },
                        selection: $session.format, height: 58,
                        selectedFill: .brand, selectedText: .white)
                }
                ShareLink(
                    item: session.shareItem,
                    preview: SharePreview(session.shareItem.previewTitle, image: session.shareItem)
                ) {
                    Text("Share image")
                }
                .buttonStyle(OutlineButtonStyle())
            }
        }
        .padding(pane.insets)
        .ignoresSafeArea(.keyboard)
        .background(Color.card.ignoresSafeArea())
        .background(BrightnessBooster())
    }

    @ViewBuilder private var messages: some View {
        if session.hasUnverifiedPrice {
            ErrorText(message: "The price in this barcode doesn’t match its price check digit. Check the number.")
                .multilineTextAlignment(.center)
                .padding(.top, 8)
        }
        if session.storageFailed {
            ErrorText(message: "Changes to this item couldn’t be saved.")
                .padding(.top, 8)
        }
    }

    /// The heights above and below a fold that crosses the space, and the gap between them.
    private func halves(of space: GeometryProxy) -> (top: CGFloat, gap: CGFloat, bottom: CGFloat)? {
        guard let fold = pane.fold else { return nil }
        let frame = space.frame(in: .global)
        let top = fold.lowerBound - frame.minY, bottom = frame.maxY - fold.upperBound
        // Room for the format name, the digits and enough of the bars to scan.
        guard top >= 0, bottom >= 120, top >= 120 || session.visibleBarcodes.count == 1 else { return nil }
        return (top, fold.upperBound - fold.lowerBound, bottom)
    }

    /// One barcode each side of the fold. One on its own goes below it, clear of the name and price.
    private func barcodes(
        in halves: (top: CGFloat, gap: CGFloat, bottom: CGFloat), width: CGFloat
    ) -> some View {
        let barcodes = session.visibleBarcodes
        return VStack(spacing: 0) {
            Group {
                if barcodes.count > 1 {
                    BarcodeFigure(barcode: barcodes[0], availableWidth: width, availableHeight: halves.top)
                }
            }
            .frame(width: width, height: halves.top)
            Color.clear.frame(height: halves.gap)
            Group {
                if let barcode = barcodes.last {
                    BarcodeFigure(barcode: barcode, availableWidth: width, availableHeight: halves.bottom)
                }
            }
            .frame(width: width, height: halves.bottom)
            .overlay(alignment: .top) {
                if barcodes.count > 1 { Rectangle().fill(Color.border).frame(height: 2) }
            }
        }
    }

    /// The design's spacing if it fits, then tighter for short phones, then scrolling.
    private func stackedBarcodes(in size: CGSize) -> some View {
        ViewThatFits(in: .vertical) {
            barcodes(availableWidth: size.width, aboveDivider: 44, belowDivider: 38)
            barcodes(availableWidth: size.width, aboveDivider: 16, belowDivider: 10)
            ScrollView {
                barcodes(availableWidth: size.width, aboveDivider: 16, belowDivider: 10)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func barcodes(
        availableWidth: CGFloat, aboveDivider: CGFloat, belowDivider: CGFloat
    ) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(session.visibleBarcodes.enumerated()), id: \.element) { index, barcode in
                if index > 0 {
                    Rectangle()
                        .fill(Color.border)
                        .frame(height: 2)
                        .padding(.top, aboveDivider)
                        .padding(.bottom, belowDivider)
                }
                BarcodeFigure(barcode: barcode, availableWidth: availableWidth)
            }
        }
    }
}

/// One barcode with its format above and its digits below.
struct BarcodeFigure: View {
    let barcode: Barcode
    let availableWidth: CGFloat
    var availableHeight = CGFloat.infinity
    @Environment(\.displayScale) private var displayScale
    @Environment(\.pane) private var pane

    var body: some View {
        VStack(spacing: 6) {
            Text(barcode.symbology.title)
                .font(.system(size: 13))
                .foregroundStyle(Color.barcodeCaption)
            if let image {
                // At its own size, never resized, so every bar edge stays on a pixel.
                Image(decorative: image, scale: displayScale)
            }
            Text(barcode.digits)
                .font(.system(size: 20, design: .monospaced))
                .tracking(2.5)
                .foregroundStyle(.black)
        }
        // Always white, so the bars scan in dark mode. It extends outwards without moving anything.
        .background { RoundedRectangle(cornerRadius: Metrics.corner).fill(.white).padding(-8) }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("\(barcode.symbology.title) barcode, \(barcode.digits)")
    }

    /// The design's bar width to the nearest pixel, or the most that fits a narrower space.
    private var image: CGImage? {
        let pattern = barcode.pattern
        let barPixels = min(
            Int((pane.style.barWidth * displayScale).rounded()),
            Int(availableWidth * displayScale) / pattern.totalWidth)
        // 64 points are for the format name, the digits and the space around them.
        let height = min(pane.style.barHeight, max(40, availableHeight - 64))
        return try? BarcodeRenderer.image(
            for: pattern, pixelWidth: barPixels * pattern.totalWidth, pixelHeight: Int(height * displayScale))
    }
}
