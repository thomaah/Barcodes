# EANKit

Barcode, GS1 UK price and saved-item logic shared by the iPhone app and its share extension.
iOS 18 or later, no third-party dependencies, no screen code. The rules come from
`../specs/Barcode library specification.md`, which is not kept in git.

## Add it to an Xcode project

1. **File > Add Package Dependencies > Add Local**, then choose this folder.
2. Add the `EANKit` product to both the app target and the share extension target.
3. Give both targets the same App Group under **Signing & Capabilities**.

Then `import EANKit` anywhere.

## Use it

```swift
let store = try SavedItemStore(appGroup: "group.your.identifier")

do {
    let input = try ClassifiedInput(text)        // typed, shared or tapped text

    if let plu = input.pluNeedingPrice {
        // Ask for a price for `plu`, then use input.barcodes(price:)
    }
    if let barcodes = input.barcodes(price: price) {   // price is a Price?, from Price(pence: 125)
        try store.recordUse(of: input)

        // On screen. Sizes are in pixels: points x display scale.
        let image = try BarcodeRenderer.image(
            for: barcodes[0].pattern, pixelWidth: 1100, pixelHeight: 400)

        // For the share sheet
        let png = try BarcodeExporter.png(for: barcodes, label: "Bananas", price: price)
    }
} catch let rejection as InputRejection {
    // .empty, .containsNonDigit, .wrongLength or .wrongCheckDigit
}
```

- Show a rendered image at its own size, `Image(decorative: image, scale: displayScale)`, never
  resized: stretching blurs the bars.
- Check `barcode.embeddedPrice?.isVerifierValid`. If it is `false`, show a warning.
- Reload `store.items(in:)` when the app returns to the foreground, as the extension may have
  added items.
- Pass a saved item's `input` back through the same steps when it is tapped.

## Decisions

- Four digits are treated as a PLU.
- A price must be 1p to £999.99. A zero-price barcode is identical to a blank price template.
- An `02` barcode with a wrong price verifier is flagged, not rejected.

## Test

`swift test`, run in this folder, runs everything on the Mac, including reading rendered images back with Apple's
barcode scanner. The scanner tests are skipped in the iOS simulator, where Vision can't run.

## Licence

Apache License, Version 2.0. See [LICENSE](../LICENSE).
