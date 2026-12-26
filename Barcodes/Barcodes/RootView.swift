// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

/// The home screen, with the open code over it in one column or beside it in landscape.
///
/// Both are always in the same container and only move, so folding or rotating the phone keeps
/// typing, scrolling and an open share sheet. A full screen cover would be closed and rebuilt.
struct RootView: View {
    @Bindable var model: HomeModel

    var body: some View {
        ScreenReader { screen, fullPane in
            let isSplit = screen.style == .landscape
            let session = isSplit ? model.sessionBesideList : model.session
            let isCovered = !isSplit && session != nil

            ZStack(alignment: .topLeading) {
                HomeView(model: model, selectedKey: isSplit ? session?.input.savedKey : nil, isCovered: isCovered)
                    .environment(\.pane, isSplit ? screen.leadingPane : fullPane)
                    .padding(.trailing, isSplit ? screen.size.width - screen.foldMiddle : 0)
                    .allowsHitTesting(!isCovered)

                ZStack {
                    if let session {
                        CodeFlowView(
                            session: session,
                            onDone: isSplit ? nil : { model.session = nil },
                            onCancel: { isSplit ? model.cancelBesideList() : (model.session = nil) })
                            // Opens the preview for touches that change nothing, such as Share image.
                            .simultaneousGesture(TapGesture().onEnded { model.openIfPreview(session) })
                            .id(session.id)
                            .transition(isSplit ? .identity : .offset(y: screen.size.height + 200))
                    } else if isSplit {
                        Text("Enter a code to see its barcode")
                            .font(.body)
                            .foregroundStyle(Color.secondaryText)
                            .multilineTextAlignment(.center)
                            .padding(screen.trailingPane.insets)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.card.ignoresSafeArea())
                    }
                }
                // Keeps VoiceOver on this screen when it covers the other.
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(isCovered ? .isModal : [])
                .environment(\.pane, isSplit ? screen.trailingPane : fullPane)
                .padding(.leading, isSplit ? screen.foldMiddle : 0)
                .animation(isSplit ? nil : .smooth(duration: 0.35), value: session?.id)
            }
            .onChange(of: screen.style) { OrientationDelegate.update() }
        }
    }
}
