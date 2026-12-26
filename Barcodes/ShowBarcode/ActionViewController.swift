// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI
import UniformTypeIdentifiers

/// The Show Barcode action. Reads the shared text, then hands over to SwiftUI.
final class ActionViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(Color.card)
        Task {
            show(ActionModel(text: await sharedText(), storage: Result { try SharedStorage.appGroup() }))
        }
    }

    private func show(_ model: ActionModel) {
        let host = UIHostingController(rootView: ActionView(model: model) { [weak self] in
            ChangeSignal.send()
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    private func sharedText() async -> String {
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        let type = UTType.plainText.identifier
        for provider in items.flatMap({ $0.attachments ?? [] })
        where provider.hasItemConformingToTypeIdentifier(type) {
            let text = await withCheckedContinuation { continuation in
                provider.loadItem(forTypeIdentifier: type) { item, _ in
                    continuation.resume(returning: Self.text(from: item))
                }
            }
            if let text { return text }
        }
        // Some apps put selected text on the item itself.
        return items.lazy.compactMap { $0.attributedContentText?.string }.first { !$0.isEmpty } ?? ""
    }

    /// Apps can hand over the same plain text in any of these forms.
    private nonisolated static func text(from item: (any NSSecureCoding)?) -> String? {
        switch item {
        case let text as String: text
        case let text as NSAttributedString: text.string
        case let data as Data: String(data: data, encoding: .utf8)
        case let url as URL: try? String(contentsOf: url, encoding: .utf8)
        default: nil
        }
    }
}
