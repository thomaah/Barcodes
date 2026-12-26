# Barcodes

An iPhone app that turns a product number into a barcode a scanner can read from the screen.

Type a barcode number or a four-digit PLU (the code used for loose items such as bananas), or
select a number in another app and choose **Show Barcode** from the share sheet. Everything runs on
the phone, with no third-party dependencies.

## What it does

- **8 digits:** shows the EAN-8 barcode, its EAN-13 equivalent, or both.
- **13 digits:** shows the EAN-13 barcode.
- **4-digit PLU, or a blank `02` price barcode:** asks for a price, then makes a GS1 UK price barcode.
- **Anything else:** explains what is wrong, such as an incorrect check digit. It never silently
  corrects a number.

Codes you generate are kept in History, and you can star them as Favourites. Barcodes can also be
shared as images.

## What's in this repository

| Folder | Holds |
| --- | --- |
| [`Barcodes`](Barcodes/README.md) | The Xcode project: the app, its Show Barcode extension, their tests and the icon artwork |
| [`EANKit`](EANKit/README.md) | The Swift package both use: number rules, barcode images and saved items |

The app and extension are screens and navigation only. Every rule lives in EANKit, so both behave
the same. The Xcode project refers to the package by relative path (`../EANKit`), so keep the two
folders side by side.

## Get started

You need Xcode 27 or later. The app runs on iOS 18 or later.

1. Open `Barcodes/Barcodes.xcodeproj`. Xcode finds EANKit by itself.
2. Choose the `Barcodes` scheme and an iPhone simulator, then run.

To run it on a phone, first set your own bundle ID and team, as described in the
[app's README](Barcodes/README.md#before-running-on-a-phone).

## Test

- **EANKit:** run `swift test` in the `EANKit` folder. No simulator is needed.
- **App:** run the `Barcodes` scheme's tests on an iPhone simulator.

## Licence

Apache License, Version 2.0. See [LICENSE](LICENSE).
