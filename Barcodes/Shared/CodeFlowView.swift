// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

/// Laid out in the environment's `pane`. Price entry if the code needs one, then its barcode. The whole of what follows an accepted number.
struct CodeFlowView: View {
    @Bindable var session: CodeSession
    /// `nil` where the barcode is always on show, which leaves out Done.
    let onDone: (() -> Void)?
    let onCancel: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if session.allBarcodes == nil {
                PriceEntryView(session: session, onCancel: onCancel)
            } else {
                BarcodeView(session: session, onDone: onDone)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.reload() }
        }
    }
}
