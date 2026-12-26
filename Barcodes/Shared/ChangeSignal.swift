// Created by thomaah under the Apache License, Version 2.0.

import Foundation

/// Tells the app that the extension has closed, so an app that is still on screen can list items again.
/// EANKit sends no change notifications, and coming to the foreground isn't enough: the action can
/// be opened over the app itself, which stays active throughout.
nonisolated enum ChangeSignal {
    static let received = Notification.Name("ExtensionDidClose")
    private static let name = "\(Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? "").changed"

    static func send() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true)
    }

    /// Reposts the signal as `received`, on the main thread. Call once, at launch.
    static func startListening() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), nil,
            { _, _, _, _, _ in
                DispatchQueue.main.async { NotificationCenter.default.post(name: ChangeSignal.received, object: nil) }
            },
            name as CFString, nil, .deliverImmediately)
    }
}
