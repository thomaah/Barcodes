// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

/// Raises the screen brightness while it is in a window and the app is active.
/// It finds the screen from its own window, because extensions have no `UIApplication.shared`.
struct BrightnessBooster: UIViewRepresentable {
    func makeUIView(context: Context) -> BoosterView { BoosterView() }
    func updateUIView(_ view: BoosterView, context: Context) {}
    static func dismantleUIView(_ view: BoosterView, coordinator: ()) { view.restore() }

    final class BoosterView: UIView {
        private var boosted: (screen: UIScreen, original: CGFloat)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            let center = NotificationCenter.default
            for name in [UIScene.willDeactivateNotification, .NSExtensionHostWillResignActive] {
                center.addObserver(self, selector: #selector(restore), name: name, object: nil)
            }
            for name in [UIScene.didActivateNotification, .NSExtensionHostDidBecomeActive] {
                center.addObserver(self, selector: #selector(raise), name: name, object: nil)
            }
        }

        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            window == nil ? restore() : raise()
        }

        /// Folding the phone resizes the window and can move it to the other display.
        override func layoutSubviews() {
            super.layoutSubviews()
            if let boosted, let screen = window?.windowScene?.screen, screen !== boosted.screen {
                restore()
                raise()
            }
        }

        @objc func raise() {
            guard boosted == nil, let screen = window?.windowScene?.screen else { return }
            boosted = (screen, screen.brightness)
            screen.brightness = 1
        }

        @objc func restore() {
            guard let boosted else { return }
            boosted.screen.brightness = boosted.original
            self.boosted = nil
        }
    }
}
