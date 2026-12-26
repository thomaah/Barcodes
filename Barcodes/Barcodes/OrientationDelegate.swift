// Created by thomaah under the Apache License, Version 2.0.

import UIKit

/// Lets the app turn on its side only on displays wide enough for two columns.
///
/// Info.plist has to allow landscape for the Duo's inner display, and other iPhones stay upright.
final class OrientationDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        Self.orientations(for: window?.windowScene?.screen.bounds.size ?? .zero)
    }

    /// The widest single column iPhones are under 500 points across.
    static func orientations(for display: CGSize) -> UIInterfaceOrientationMask {
        min(display.width, display.height) >= 600 ? .allButUpsideDown : .portrait
    }

    /// Asks again, as folding the phone changes the display.
    static func update() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
        }
    }
}
