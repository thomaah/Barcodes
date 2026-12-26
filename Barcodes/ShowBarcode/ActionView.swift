// Created by thomaah under the Apache License, Version 2.0.

import EANKit
import Observation
import SwiftUI

@Observable
final class ActionModel {
    var text: String {
        didSet { if text != oldValue { message = nil } }
    }
    private(set) var message: String?
    private(set) var session: CodeSession?

    @ObservationIgnored private let storage: Result<SharedStorage, any Error>

    init(text: String, storage: Result<SharedStorage, any Error>) {
        self.text = text
        self.storage = storage
        // With no text there is nothing to complain about yet: just show the empty field.
        if !text.isEmpty { generate() }
    }

    func generate() {
        do {
            let input = try ClassifiedInput(text)
            session = CodeSession(input: input, storage: try storage.get())
        } catch let reason as InputRejection {
            message = reason.message
        } catch {
            message = "Your saved items couldn’t be opened."
        }
    }
}

struct ActionView: View {
    @Bindable var model: ActionModel
    let onClose: () -> Void

    var body: some View {
        ScreenReader { screen, fullPane in
            // One column. In landscape it takes the side of the fold where the app shows barcodes.
            let isSplit = screen.style == .landscape
            ActionScreen(model: model, onClose: onClose)
                .environment(\.pane, isSplit ? screen.trailingPane : fullPane)
                .padding(.leading, isSplit ? screen.foldMiddle : 0)
        }
        .background(Color.card.ignoresSafeArea())
    }
}

private struct ActionScreen: View {
    @Bindable var model: ActionModel
    let onClose: () -> Void
    @Environment(\.pane) private var pane

    var body: some View {
        if let session = model.session {
            CodeFlowView(session: session, onDone: onClose, onCancel: onClose)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                BarTextButton(title: "Cancel", action: onClose)
                Text("Check this number")
                    .font(.title2.bold())
                    .foregroundStyle(Color.mainText)
                    .accessibilityAddTraits(.isHeader)
                if let message = model.message {
                    ErrorText(message: message)
                }
                NumberEntry(screenID: "action", text: $model.text, onGenerate: model.generate)
                Spacer()
            }
            .padding(.top, pane.insets.top)
            .padding(.leading, pane.insets.leading)
            .padding(.trailing, pane.insets.trailing)
            .background(Color.card.ignoresSafeArea())
        }
    }
}
