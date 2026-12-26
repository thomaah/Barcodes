// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

@main
struct BarcodesApp: App {
    @UIApplicationDelegateAdaptor private var orientations: OrientationDelegate
    @State private var model = HomeModel(storage: Result { try SharedStorage.appGroup() })

    init() {
        #if DEBUG
        // UI tests start from an empty list.
        if CommandLine.arguments.contains("-resetData"), let storage = try? SharedStorage.appGroup() {
            for item in (try? storage.store.items()) ?? [] { try? storage.store.delete(item.key) }
            storage.format = .both
        }
        #endif
        ChangeSignal.startListening()
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}
