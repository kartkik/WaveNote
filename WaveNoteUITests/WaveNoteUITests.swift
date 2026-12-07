//
//  WaveNoteUITests.swift
//  WaveNoteUITests
//
//  Created by twixx on 09/06/26.
//

import XCTest

final class WaveNoteUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testNavigatesBetweenNotesAndFavorites() {
        let app = XCUIApplication()
        app.launch()
        finishWelcome(in: app)

        XCTAssertTrue(app.navigationBars["VoicePad"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Favorites"].tap()
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Notes"].tap()
        XCTAssertTrue(app.navigationBars["VoicePad"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCreatesAndReopensWrittenNote() {
        let app = XCUIApplication()
        app.launch()
        finishWelcome(in: app)
        let title = "Written note " + String(UUID().uuidString.prefix(8))
        app.buttons["Write"].tap()
        let titleField = app.textFields["Title"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText(title)
        let body = app.textViews["Note Body"]
        body.tap()
        body.typeText("A saved note without an audio file.")
        app.navigationBars["New Note"].buttons["Save"].tap()

        let card = app.staticTexts[title].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        let summary = app.buttons["Open Summary for \(title)"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        summary.tap()
        XCTAssertTrue(app.staticTexts["Action Items"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.staticTexts["A saved note without an audio file."].waitForExistence(timeout: 5))
        app.buttons["Note Actions"].tap()
        app.buttons["Delete Note"].tap()
        app.buttons["Delete Note"].tap()
    }

    @MainActor
    func testLocalSubscriptionPreviews() throws {
        #if targetEnvironment(simulator)
        let app = XCUIApplication()
        app.launchArguments = ["-VoicePadPreviewUnsubscribed"]
        app.launch()
        finishWelcome(in: app)
        let upgrade = app.buttons["Upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 8))

        app.terminate()
        app.launchArguments = ["-VoicePadPreviewSubscribed"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Settings"].waitForExistence(timeout: 8))
        app.tabBars.buttons["Settings"].tap()
        app.buttons["Subscription"].tap()
        XCTAssertTrue(app.staticTexts["Annual Subscription Active"].waitForExistence(timeout: 8))
        app.tabBars.buttons["Notes"].tap()
        XCTAssertFalse(upgrade.exists)

        app.terminate()
        app.launchArguments = ["-VoicePadPreviewUnsubscribed"]
        app.launch()
        XCTAssertTrue(upgrade.waitForExistence(timeout: 8))
        #else
        throw XCTSkip("Subscription previews require a Debug build on an iPhone simulator.")
        #endif
    }

    @MainActor
    func testHomeUpgradeSheetCanBeOpenedAndDismissed() {
        let app = XCUIApplication()
        app.launch()
        finishWelcome(in: app)

        let upgrade = app.buttons["Upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 5))
        upgrade.tap()
        XCTAssertTrue(app.staticTexts["Upgrade VoicePad"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["See live captions while recording"].exists)
        app.buttons["Close Upgrade"].tap()
        let record = app.buttons["Record with Live Transcript"]
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        record.tap()
        XCTAssertTrue(app.buttons["Record Audio Only"].waitForExistence(timeout: 5))
        if app.staticTexts["Your first transcription includes up to 60 seconds free."].exists {
            XCTAssertTrue(app.buttons["Start Free Recording"].isHittable)
        } else {
            XCTAssertTrue(app.staticTexts["You’ve used your one-time transcription preview."].exists)
            XCTAssertFalse(app.buttons["Start Free Recording"].exists)
        }
    }

    @MainActor
    func testWidgetShortcutsOpenIntendedScreens() throws {
        let app = XCUIApplication()
        app.launch()
        finishWelcome(in: app)

        app.open(try XCTUnwrap(URL(string: "voicepad://agenda")))
        XCTAssertTrue(app.navigationBars["Agenda"].waitForExistence(timeout: 5))

        app.open(try XCTUnwrap(URL(string: "voicepad://write")))
        XCTAssertTrue(app.navigationBars["New Note"].waitForExistence(timeout: 5))
        app.navigationBars["New Note"].buttons["Cancel"].tap()

        app.open(try XCTUnwrap(URL(string: "voicepad://record")))
        XCTAssertTrue(app.buttons["Record Audio Only"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Upgrade VoicePad"].exists)
    }

    @MainActor
    func testChangesTranscriptionModelWithBrandedNames() {
        let app = XCUIApplication()
        app.launch()
        finishWelcome(in: app)
        app.tabBars.buttons["Settings"].tap()

        let models = app.descendants(matching: .any)["transcriptionModelSettings"].firstMatch
        if !models.isHittable { app.swipeUp() }
        models.tap()
        let picker = app.descendants(matching: .any)["transcriptionModelPicker"].firstMatch
        if !picker.isHittable { app.swipeUp() }
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        XCTAssertTrue(app.buttons["Ultra"].exists)
        app.buttons["Low"].tap()
        XCTAssertTrue(picker.label.contains("Low"))
        XCTAssertFalse(picker.label.contains("MB"))
        XCTAssertFalse(picker.label.contains("Whisper"))
    }

    @MainActor
    func testDictationScreenCanReviewAndCopyDraft() {
        let app = XCUIApplication()
        app.launch()
        finishWelcome(in: app)
        app.buttons["Keyboard Dictation"].tap()
        XCTAssertTrue(app.navigationBars["Keyboard Dictation"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Start Dictation"].exists || app.buttons["Subscribe to Dictate"].exists)
        let draft = app.textViews["Dictation Draft"]
        draft.tap()
        draft.typeText("A draft to review")
        let copy = app.buttons["Copy Dictation"]
        if !copy.isHittable { app.swipeUp() }
        copy.tap()
        XCTAssertTrue(app.staticTexts["Copied. Paste your draft in the other app."].waitForExistence(timeout: 5))
    }

    @MainActor
    func testRedRecordAndWelcomeControlsInBothAppearances() {
        let app = XCUIApplication()
        for appearance in ["Light", "Dark"] {
            app.launchArguments = ["-appearance", appearance]
            app.launch()
            finishWelcome(in: app)
            let record = app.buttons["Record with Live Transcript"]
            XCTAssertTrue(record.waitForExistence(timeout: 5))
            XCTAssertTrue(record.isHittable)
            app.tabBars.buttons["Settings"].tap()
            let showWelcome = app.buttons["Show Welcome Screen"]
            for _ in 0..<3 where !showWelcome.isHittable { app.swipeUp() }
            XCTAssertTrue(showWelcome.isHittable)
            showWelcome.tap()
            XCTAssertTrue(app.staticTexts["Welcome to VoicePad"].waitForExistence(timeout: 5))
            let continueButton = app.buttons["Continue"]
            XCTAssertTrue(continueButton.isHittable)
            continueButton.tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            app.terminate()
        }
    }

    @MainActor
    private func finishWelcome(in app: XCUIApplication) {
        let welcome = app.buttons["Continue"]
        if welcome.exists {
            if welcome.isEnabled {
                welcome.tap()
            } else {
                app.buttons["Set Up Later"].tap()
            }
        }
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
