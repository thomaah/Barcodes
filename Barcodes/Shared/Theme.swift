// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

extension Color {
    /// Filled buttons, which carry white text.
    static let brand = Color(light: 0x1F5FBF, dark: 0x1F5FBF)
    /// Links, outlines and the star. Lighter in dark mode, to stay readable.
    static let brandText = Color(light: 0x1F5FBF, dark: 0x7DB0FF)
    static let listBackground = Color(light: 0xF2F2F7, dark: 0x000000)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let mainText = Color(light: 0x111114, dark: 0xF2F2F7)
    static let secondaryText = Color(light: 0x5C5C63, dark: 0xAEAEB4)
    static let errorText = Color(light: 0xA81818, dark: 0xFF8A80)
    static let selectorTrack = Color(light: 0xE3E3E8, dark: 0x2C2C2E)
    static let selectedSegment = Color(light: 0xFFFFFF, dark: 0x636366)
    static let border = Color(light: 0xC7C7CC, dark: 0x48484A)
    static let dashedBorder = Color(light: 0x8E8E93, dark: 0x8E8E93)
    /// The format name on the barcode's panel, which is white in both appearances.
    static let barcodeCaption = Color(light: 0x5C5C63, dark: 0x5C5C63)

    nonisolated init(light: UInt32, dark: UInt32) {
        // SwiftUI may resolve colours off the main thread, so this closure can't be main-actor bound.
        self.init(uiColor: UIColor { @Sendable traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

enum Metrics {
    static let margin: CGFloat = 16
    static let corner: CGFloat = 14
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.brand, in: .rect(cornerRadius: Metrics.corner))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(.rect)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.brandText)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.card, in: .rect(cornerRadius: Metrics.corner))
            .overlay { RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.brandText) }
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.rect)
    }
}

/// Done and Cancel.
struct BarTextButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body)
                .foregroundStyle(Color.brandText)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

struct FavouriteButton: View {
    let isFavourite: Bool
    let itemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isFavourite ? "star.fill" : "star")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(isFavourite ? Color.brandText : Color.secondaryText)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Favourite \(itemName)")
        .accessibilityValue(isFavourite ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

/// The segmented control from the design, which is taller than the system one.
struct SelectorBar<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    let height: CGFloat
    var selectedFill = Color.selectedSegment
    var selectedText = Color.mainText

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(.headline)
                        .foregroundStyle(isSelected ? selectedText : Color.mainText)
                        .frame(maxWidth: .infinity, minHeight: height)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 11).fill(selectedFill).padding(3)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(Color.selectorTrack, in: .rect(cornerRadius: Metrics.corner))
    }
}

struct ItemNameField: View {
    @Binding var name: String
    @Environment(\.pane) private var pane

    var body: some View {
        TextField(
            "Item name", text: $name,
            prompt: Text("Add item name").foregroundStyle(Color.secondaryText))
            .font(.system(size: 30, weight: .bold))
            .minimumScaleFactor(0.5)
            .foregroundStyle(Color.mainText)
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .padding(.horizontal, 12)
            .frame(height: pane.style.nameHeight)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.corner)
                    .strokeBorder(Color.dashedBorder, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .allowsHitTesting(false)
            }
            .accessibilityIdentifier("itemName")
    }
}

/// The number field and Generate button, used on the home screen and to correct shared text.
struct NumberEntry: View {
    /// Tells the app's field from the extension's, which can both be on screen in UI tests.
    let screenID: String
    @Binding var text: String
    let onGenerate: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            TextField(
                "Barcode or PLU", text: $text,
                prompt: Text("Barcode or PLU").foregroundStyle(Color.secondaryText))
                .font(.title3)
                .foregroundStyle(Color.mainText)
                .keyboardType(.numberPad)
                .focused($isFocused)
                .padding(.horizontal, Metrics.margin)
                .frame(minHeight: 52)
                .background(Color.card, in: .rect(cornerRadius: Metrics.corner))
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.corner)
                        .strokeBorder(Color.border)
                        .allowsHitTesting(false)
                }
                .accessibilityIdentifier("\(screenID)Number")
            Button("Generate") {
                isFocused = false
                onGenerate()
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("\(screenID)Generate")
        }
    }
}

struct ErrorText: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(Color.errorText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("errorMessage")
    }
}
