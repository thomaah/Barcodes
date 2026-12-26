# Barcodes

The iPhone app and its **Show Barcode** action extension. All number, image and storage rules come
from [EANKit](../EANKit/README.md), the package in the folder next to this one. This project is screens and navigation only.

| Folder | Holds |
| --- | --- |
| `Barcodes` | App entry point and home screen |
| `ShowBarcode` | Action extension: reads shared text, and the “Check this number” screen |
| `Shared` | Price entry, barcode screen, sharing and styles, compiled into both targets |
| `Config` | Info.plists and the App Group entitlement |
| `Barcodes-icons` | Icon artwork, not compiled into the app |

## Before running on a phone

1. In the **project's** build settings, change `APP_BUNDLE_ID` from `com.example.Barcodes` to your own.
   The extension's bundle ID and the App Group (`group.` + the same ID) follow from it.
2. Under **Signing & Capabilities**, choose your team for both `Barcodes` and `ShowBarcode`.

## iPhone Duo

`Shared/Pane.swift` picks one of four layouts from the size class, window shape and safe areas, never
the device model, and gives each screen its margins and sizes. The fold comes from the system's
reserved regions, or the middle of the window if none is reported.

`RootView` keeps the home screen and the open code in one container and only moves them. Don't put
the code in a cover or sheet: folding the phone would close it and lose what was being typed.

The Info.plist allows landscape, but `OrientationDelegate` keeps displays under 600 points wide upright.

## Test

Run the `Barcodes` scheme's tests on an iPhone simulator. UI tests start by emptying the app's saved
items, so don't run them on a phone whose history you want to keep.
