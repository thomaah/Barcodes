// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

struct PriceEntryView: View {
    @Bindable var session: CodeSession
    let onCancel: () -> Void
    @Environment(\.pane) private var pane

    private let keys = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["00", "0"]]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                BarTextButton(title: "Cancel", action: onCancel)
                Spacer()
            }
            .padding(.bottom, 8)

            ItemNameField(name: $session.name)
            Text("PLU \(session.input.pluNeedingPrice?.digits ?? "")")
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(Color.secondaryText)
                .padding(.top, 12)

            if pane.style != .phone { Spacer(minLength: 0) }
            Text(session.entry.formatted)
                .font(.system(size: 64, weight: .bold))
                .foregroundStyle(Color.mainText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.top, pane.style == .phone ? 28 : 0)
                .accessibilityIdentifier("price")

            Spacer(minLength: 12)
            keypad
                .layoutPriority(1)

            Button("Show barcode") {
                if let price = session.entry.price { session.showBarcode(at: price) }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(session.entry.price == nil)
            .padding(.top, 16)
        }
        .padding(pane.insets)
        .ignoresSafeArea(.keyboard)
        .background(Color.listBackground.ignoresSafeArea())
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(keys, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { key in
                        keyButton { session.entry.append(key) } label: { Text(key) }
                    }
                    if row.count < 3 {
                        keyButton { session.entry.delete() } label: { Image(systemName: "delete.left") }
                            .accessibilityLabel("Delete")
                    }
                }
            }
        }
    }

    private func keyButton(
        action: @escaping () -> Void, @ViewBuilder label: () -> some View
    ) -> some View {
        Button(action: action) {
            label()
                .font(.system(size: 24))
                .foregroundStyle(Color.mainText)
                .frame(maxWidth: .infinity)
                // Shorter only where the design's height doesn't fit, such as a short Split View.
                .frame(minHeight: pane.style == .phone ? pane.style.keyHeight : 32, maxHeight: pane.style.keyHeight)
                .background(Color.card, in: .rect(cornerRadius: Metrics.corner))
                .contentShape(.rect)
        }
        .buttonStyle(KeyStyle())
    }

    private struct KeyStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.opacity(configuration.isPressed ? 0.5 : 1)
        }
    }
}
