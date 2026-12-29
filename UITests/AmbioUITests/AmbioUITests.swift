// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

final class AmbioUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ambioUITestReset"]
        app.launch()
    }

    private func tapWhenHittable(_ element: XCUIElement, timeout: TimeInterval = 8) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing element: \(element)")
        if !element.isHittable {
            let scroll = app.scrollViews.firstMatch
            for _ in 0..<4 where !element.isHittable {
                scroll.swipeUp()
            }
        }
        element.tap()
    }

    func testLaunchTimerDisplayAndModeToggle() {
        XCTAssertTrue(app.otherElements["homeScreen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["timerValueLabel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["timerValueLabel"].label, "25:00")
        XCTAssertEqual(app.staticTexts["timerStatusLabel"].label, "Ready")

        let ambientBtn = app.buttons["modeAmbientButton"]
        XCTAssertTrue(ambientBtn.waitForExistence(timeout: 5))
        ambientBtn.tap()
        XCTAssertTrue(app.staticTexts["timerStatusLabel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["timerStatusLabel"].label, "Ambient Mode")
        XCTAssertEqual(app.staticTexts["timerValueLabel"].label, "∞")

        app.buttons["modeTimerButton"].tap()
        XCTAssertEqual(app.staticTexts["timerStatusLabel"].label, "Ready")
    }

    func testSoundMixerActivateAdjustAndSavePreset() {
        let openPicker = app.buttons["openSoundPickerButton"]
        XCTAssertTrue(openPicker.waitForExistence(timeout: 10))
        openPicker.tap()

        XCTAssertTrue(app.staticTexts["soundPickerTitle"].waitForExistence(timeout: 5))
        tapWhenHittable(app.buttons["soundCard_fireplace"])
        tapWhenHittable(app.buttons["soundCard_ocean"])

        XCTAssertTrue(app.staticTexts["mixCountLabel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["mixCountLabel"].label, "3 / 3")

        // Close picker sheet via Done button
        tapWhenHittable(app.buttons["closeSoundPickerButton"])
        XCTAssertTrue(app.otherElements["homeScreen"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["currentMixTitle"].label, "3 sounds")

        // Open Saved Mixes library and save current mix as preset
        tapWhenHittable(app.buttons["openMixesButton"])
        XCTAssertTrue(app.staticTexts["mixesTitleLabel"].waitForExistence(timeout: 5))
        tapWhenHittable(app.buttons["saveCurrentMixButton"])

        let nameField = app.textFields["newMixNameTextField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Focus Storm")

        // Dismiss software keyboard if visible before tapping Save Preset
        if app.keyboards.count > 0 {
            app.keyboards.buttons["return"].tap()
        }
        tapWhenHittable(app.buttons["confirmSaveMixButton"])
        XCTAssertTrue(app.buttons["loadPreset_Focus Storm"].waitForExistence(timeout: 5))

        // Load a built-in preset (Rainy Café)
        tapWhenHittable(app.buttons["loadPreset_Rainy Café"])
        app.buttons["mixesBackButton"].tap()
        XCTAssertTrue(app.staticTexts["currentMixTitle"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["currentMixTitle"].label, "Rain + Café")
    }

    func testStartPauseAndResetFocusTimer() {
        let playBtn = app.buttons["playPauseButton"]
        XCTAssertTrue(playBtn.waitForExistence(timeout: 10))
        playBtn.tap()

        // Reset button appears when timer is running
        XCTAssertTrue(app.buttons["resetTimerButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["timerStatusLabel"].label, "Focus")

        // Pause
        playBtn.tap()
        XCTAssertTrue(app.staticTexts["timerStatusLabel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["timerStatusLabel"].label, "Paused")

        // Reset
        app.buttons["resetTimerButton"].tap()
        XCTAssertTrue(app.staticTexts["timerStatusLabel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["timerStatusLabel"].label, "Ready")
    }

    func testCustomPresetAndPlanEditorFlow() {
        XCTAssertTrue(app.buttons["preset_CUSTOM"].waitForExistence(timeout: 10))
        app.buttons["preset_CUSTOM"].tap()

        let plusBtn = app.buttons["customFocusPlus"]
        XCTAssertTrue(plusBtn.waitForExistence(timeout: 5))
        plusBtn.tap()
        XCTAssertEqual(app.staticTexts["timerValueLabel"].label, "26:00")

        // Switch to PLAN preset and open editor
        let planBtn = app.buttons["preset_PLAN"]
        XCTAssertTrue(planBtn.waitForExistence(timeout: 5))
        if !planBtn.isHittable { app.scrollViews.firstMatch.swipeUp() }
        planBtn.tap()

        let editBtn = app.buttons["editPlanButton"]
        XCTAssertTrue(editBtn.waitForExistence(timeout: 5))
        if !editBtn.isHittable { app.scrollViews.firstMatch.swipeUp() }
        editBtn.tap()

        XCTAssertTrue(app.buttons["planAddStepButton"].waitForExistence(timeout: 5))
        app.buttons["planAddStepButton"].tap()
        XCTAssertTrue(app.buttons["planDoneButton"].waitForExistence(timeout: 5))
        app.buttons["planDoneButton"].tap()
    }

    func testNavigateStatsSettingsAndAboutCredits() {
        // Open Stats
        tapWhenHittable(app.buttons["openStatsButton"])
        XCTAssertTrue(app.staticTexts["statsTitleLabel"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["statsEmptyLabel"].waitForExistence(timeout: 5))
        app.buttons["statsBackButton"].tap()

        // Open Settings
        XCTAssertTrue(app.buttons["openSettingsButton"].waitForExistence(timeout: 5))
        app.buttons["openSettingsButton"].tap()
        XCTAssertTrue(app.staticTexts["settingsTitleLabel"].waitForExistence(timeout: 5))

        let effectsToggle = app.switches["settingsEffectsToggle"]
        XCTAssertTrue(effectsToggle.waitForExistence(timeout: 5))
        effectsToggle.tap()

        let breakSoundToggle = app.switches["settingsBreakSoundToggle"]
        XCTAssertTrue(breakSoundToggle.waitForExistence(timeout: 5))
        breakSoundToggle.tap()

        // Open About & Credits
        let aboutBtn = app.buttons["openAboutButton"]
        if !aboutBtn.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(aboutBtn.waitForExistence(timeout: 5))
        aboutBtn.tap()

        XCTAssertTrue(app.staticTexts["aboutTitleLabel"].waitForExistence(timeout: 5))
        app.buttons["aboutBackButton"].tap()
        XCTAssertTrue(app.staticTexts["settingsTitleLabel"].waitForExistence(timeout: 5))
        app.buttons["settingsBackButton"].tap()
        XCTAssertTrue(app.otherElements["homeScreen"].waitForExistence(timeout: 5))
    }
}
