// Created by thomaah under the Apache License, Version 2.0.

import CoreTransferable
import EANKit
import Foundation

/// Makes EANKit's export image when the share sheet asks for it, not on every edit.
nonisolated struct BarcodeShareItem: Transferable, Sendable {
    let barcodes: [Barcode]
    let name: String
    let price: Price?

    func png() throws -> Data {
        try BarcodeExporter.png(for: barcodes, label: name, price: price)
    }

    /// Shown by the share sheet itself, not drawn in the image.
    var previewTitle: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? barcodes.first?.digits ?? "" : trimmed
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { try $0.png() }
            .suggestedFileName { "Barcode \($0.barcodes.first?.digits ?? "").png" }
    }
}
