// Created by thomaah under the Apache License, Version 2.0.

import XCTest

/// The handoff's acceptance checks, driven through the real app and extension.
@MainActor
final class BarcodesUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["-resetData"]
        app.launch()
    }

    private func generate(_ text: String, on screen: String = "home") {
        let field = app.textFields["\(screen)Number"]
        field.tap()
        field.typeText(text)
        app.buttons["\(screen)Generate"].tap()
    }

    private func barcode(_ format: String, _ digits: String) -> XCUIElement {
        app.images["\(format) barcode, \(digits)"]
    }

    /// Closes the barcode, waiting for it to finish sliding first in and then out.
    private func tapDone() {
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.5)
        done.tap()
        XCTAssertTrue(app.switches["star"].waitForNonExistence(timeout: 5))
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testEightDigitCodeAndSelector() {
        generate("96385074")
        let ean8 = barcode("EAN-8", "96385074"), ean13 = barcode("EAN-13", "0000096385074")
        XCTAssertTrue(ean8.waitForExistence(timeout: 5))
        XCTAssertTrue(ean13.exists)
        attach("both")
        app.buttons["EAN-8"].tap()
        XCTAssertTrue(ean8.exists)
        XCTAssertFalse(ean13.exists)
        app.buttons["EAN-13"].tap()
        XCTAssertTrue(ean13.exists)
        XCTAssertFalse(ean8.exists)
    }

    func testPriceEntry() {
        generate("4011")
        let show = app.buttons["Show barcode"]
        XCTAssertTrue(show.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["price"].label, "£0.00")
        XCTAssertFalse(show.isEnabled)
        for key in ["1", "2", "5", "00", "Delete"] { app.buttons[key].tap() }
        // 00 would take 125 to 12500, and delete then leaves 1250.
        XCTAssertEqual(app.staticTexts["price"].label, "£12.50")
        app.buttons["Delete"].tap()
        XCTAssertEqual(app.staticTexts["price"].label, "£1.25")
        attach("price")
        show.tap()
        XCTAssertTrue(barcode("EAN-13", "0240111001255").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Both"].exists)
        attach("priced barcode")
        app.buttons["Done"].tap()

        app.buttons["row-4011"].tap()
        XCTAssertTrue(show.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["price"].label, "£0.00")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(show.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["homeGenerate"].isHittable)
    }

    /// Matters most on the Duo's outer display, which is short.
    func testBothFormatsFitWithoutScrolling() {
        generate("96385074")
        let ean8 = barcode("EAN-8", "96385074"), ean13 = barcode("EAN-13", "0000096385074")
        XCTAssertTrue(ean13.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(ean8.frame.maxY, ean13.frame.minY + 16)
        XCTAssertLessThanOrEqual(ean13.frame.maxY, app.buttons["Both"].frame.minY + 8)
        XCTAssertTrue(app.buttons["Share image"].isHittable)
        XCTAssertEqual(app.scrollViews.count, 0)
    }

    func testKeyboardLeavesGenerateVisible() {
        app.textFields["homeNumber"].tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        attach("keyboard")
        XCTAssertTrue(app.textFields["homeNumber"].isHittable)
        XCTAssertLessThanOrEqual(app.buttons["homeGenerate"].frame.maxY, keyboard.frame.minY)
    }

    func testRejectionStaysThenClears() {
        generate("4006381333930")
        let error = app.staticTexts["errorMessage"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["homeNumber"].value as? String, "4006381333930")
        attach("rejection")
        app.textFields["homeNumber"].tap()
        app.textFields["homeNumber"].typeText("1")
        XCTAssertFalse(error.exists)
    }

    func testNameFavouriteAndOrder() {
        generate("96385074")
        let name = app.textFields["itemName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Semi-skimmed 2L\n")
        // By identifier, as tests also see the row behind, which VoiceOver doesn't.
        XCTAssertEqual(app.switches["star"].label, "Favourite Semi-skimmed 2L")
        app.switches["star"].tap()
        tapDone()
        generate("4006381333931")
        tapDone()

        let milk = app.buttons["row-96385074"], pens = app.buttons["row-4006381333931"]
        XCTAssertTrue(milk.waitForExistence(timeout: 5))
        XCTAssertLessThan(pens.frame.minY, milk.frame.minY)
        attach("history")
        milk.tap()
        XCTAssertEqual(name.value as? String, "Semi-skimmed 2L")
        tapDone()
        XCTAssertLessThan(milk.frame.minY, pens.frame.minY)
        XCTAssertEqual(app.buttons.matching(identifier: "row-96385074").count, 1)

        app.buttons["Favourites"].tap()
        XCTAssertTrue(milk.exists)
        XCTAssertFalse(pens.exists)
        app.switches["star-96385074"].tap()
        XCTAssertTrue(app.staticTexts["Tap a star to keep a code here."].waitForExistence(timeout: 5))
    }

    func testSwipeToDelete() {
        for code in ["96385074", "4006381333931"] {
            generate(code)
            tapDone()
        }
        let milk = app.buttons["row-96385074"]
        XCTAssertTrue(milk.waitForExistence(timeout: 5))
        milk.swipeLeft()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        attach("swipe")
        app.buttons["Delete"].tap()
        XCTAssertTrue(milk.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["row-4006381333931"].exists)
    }

    func testShareSheetOpens() {
        generate("4006381333931")
        app.buttons["Share image"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15))
        attach("share sheet")
        // Saving needs the photo permission text in Info.plist, or iOS ends the app.
        app.descendants(matching: .any)["Save Image"].firstMatch.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Shares text selected in the app's own number field, as any other app would.
    private func openExtension(with text: String) {
        let field = app.textFields["homeNumber"]
        field.tap()
        field.typeText(text)
        field.press(forDuration: 1.2)
        let selectAll = app.menuItems["Select All"]
        if selectAll.waitForExistence(timeout: 3) { selectAll.tap() }
        let share = app.descendants(matching: .any)["Share…"].firstMatch
        for _ in 0..<4 where !share.waitForExistence(timeout: 1) {
            app.buttons["Next Page"].tap()
        }
        share.tap()
        let action = app.descendants(matching: .any)["Show Barcode"].firstMatch
        if !action.waitForExistence(timeout: 5) {
            let more = app.descendants(matching: .any)["View More"].firstMatch
            if more.exists { more.tap() } else { app.swipeUp() }
        }
        XCTAssertTrue(action.waitForExistence(timeout: 5))
        attach("share sheet with action")
        action.tap()
    }

    func testExtensionPriceEntryAndSharing() {
        openExtension(with: "4011")
        let show = app.buttons["Show barcode"]
        XCTAssertTrue(show.waitForExistence(timeout: 15))
        XCTAssertFalse(show.isEnabled)
        for key in ["1", "2", "5"] { app.buttons[key].tap() }
        show.tap()
        XCTAssertTrue(barcode("EAN-13", "0240111001255").waitForExistence(timeout: 5))
        app.buttons["Share image"].tap()
        let save = app.descendants(matching: .any)["Save Image"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        attach("extension share")
        save.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 4) { allow.tap() }
        XCTAssertTrue(barcode("EAN-13", "0240111001255").waitForExistence(timeout: 5))
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["row-4011"].waitForExistence(timeout: 10))
    }

    func testExtensionShowsSavedName() {
        generate("4006381333931")
        let name = app.textFields["itemName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Pens\n")
        app.buttons["Done"].firstMatch.tap()
        openExtension(with: "4006381333931")
        XCTAssertTrue(barcode("EAN-13", "4006381333931").waitForExistence(timeout: 15))
        XCTAssertEqual(name.value as? String, "Pens")
        XCTAssertFalse(app.buttons["Both"].exists)
    }

    func testExtensionCancelSavesNothing() {
        openExtension(with: "4011")
        XCTAssertTrue(app.buttons["Show barcode"].waitForExistence(timeout: 15))
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Show barcode"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Codes you generate appear here."].exists)
        XCTAssertFalse(app.buttons["row-4011"].exists)
    }

    func testExtensionCorrectsANumberAndSavesToHistory() {
        openExtension(with: "9638507")

        // Correct it in place.
        XCTAssertTrue(app.staticTexts["Check this number"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["errorMessage"].label, "Needs 8 or 13 digits. This has 7.")
        attach("extension rejection")
        generate("4", on: "action")
        XCTAssertTrue(barcode("EAN-8", "96385074").waitForExistence(timeout: 5))
        XCTAssertTrue(barcode("EAN-13", "0000096385074").exists)
        let name = app.textFields["itemName"]
        name.tap()
        name.typeText("Milk\n")
        attach("extension barcode")
        app.buttons["Done"].firstMatch.tap()

        // The app is still open behind, and picks up the item and its name.
        let row = app.buttons["row-96385074"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("Milk"), row.label)
        attach("history after extension")
    }
}
