// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - InstrumentedTest.kt

import XCTest

final class CompassUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--ui-test-mode", "--reset-settings"]
        app.launch()
        waitUntilCompassIsDisplayed()
    }

    // MARK: - Helpers

    private func waitUntilCompassIsDisplayed() {
        let rose = app.otherElements["compass_rose"].firstMatch
        XCTAssertTrue(rose.waitForExistence(timeout: 10), "Compass rose should appear on launch")
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func openSettings() {
        element("settings_button").tap()
        XCTAssertTrue(element("settings_title").waitForExistence(timeout: 5), "Settings screen should appear")
    }

    private func navigateBack() {
        element("navigate_back_button").tap()
    }

    private func gentleScrollUp() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.44))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func scrollAndTap(_ identifier: String, maxSwipes: Int = 8) {
        let target = element(identifier)
        var swipes = 0
        while !target.isHittable && swipes < maxSwipes {
            gentleScrollUp()
            swipes += 1
        }
        target.tap()
    }

    // MARK: - Ported InstrumentedTest tests

    func testInitialState() {
        XCTAssertTrue(element("top_bar_title").waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings_button").isHittable)
        XCTAssertTrue(element("sensor_status_button").isHittable)
        XCTAssertTrue(element("orientation_lock_button").isHittable)
        XCTAssertTrue(element("true_north_toggle_button").isHittable)
    }

    func testCompassNorthAndSouth() {
        let rose = element("compass_rose")
        XCTAssertTrue(rose.waitForExistence(timeout: 5))
        // Default simulated yaw=0 -> North, 0°
        let initialValue = rose.value as? String ?? ""
        XCTAssertTrue(initialValue.contains("North") || initialValue.contains("0°"), "Unexpected rose value: \(initialValue)")

        // Re-launch facing South (180°) via simulated sensor launch arguments
        app.terminate()
        app.launchArguments = ["--ui-test-mode", "--reset-settings", "--sim-yaw", "180"]
        app.launch()
        waitUntilCompassIsDisplayed()
        let southValue = element("compass_rose").value as? String ?? ""
        XCTAssertTrue(southValue.contains("South") && southValue.contains("180°"), "Expected South 180°, got \(southValue)")
    }

    func testCompassIntercardinalDirections() {
        let sectorCases: [(Float, String, String)] = [
            (22.5, "North-northeast", "22°"),
            (67.5, "East-northeast", "68°"),
            (112.5, "East-southeast", "112°"),
            (157.5, "South-southeast", "158°"),
            (202.5, "South-southwest", "202°"),
            (247.5, "West-southwest", "248°"),
            (292.5, "West-northwest", "292°"),
            (337.5, "North-northwest", "338°"),
        ]

        for (index, testCase) in sectorCases.enumerated() {
            if index > 0 {
                app.terminate()
            }
            app.launchArguments = ["--ui-test-mode", "--reset-settings", "--sim-yaw", "\(testCase.0)"]
            app.launch()
            waitUntilCompassIsDisplayed()
            let value = element("compass_rose").value as? String ?? ""
            XCTAssertTrue(
                value.contains(testCase.1),
                "Expected \(testCase.1) for yaw \(testCase.0), got \(value)"
            )
        }
    }

    func testSightingStripShownWhenUpright() {
        app.terminate()
        app.launchArguments = ["--ui-test-mode", "--reset-settings", "--sim-pitch", "90"]
        app.launch()
        let strip = element("compass_strip")
        XCTAssertTrue(strip.waitForExistence(timeout: 10), "Sighting strip should be shown at pitch 90°")
    }

    func testHoldLevelHintShownWhenFaceDown() {
        app.terminate()
        app.launchArguments = ["--ui-test-mode", "--reset-settings", "--sim-pitch", "180"]
        app.launch()
        let hint = element("hold_level_hint")
        XCTAssertTrue(hint.waitForExistence(timeout: 10), "Hold level hint should be shown at pitch 180°")
    }

    func testSensorStatusDialogShowsAccuracyLevels() {
        element("sensor_status_button").tap()
        XCTAssertTrue(element("sensor_status_dialog").waitForExistence(timeout: 5))
        // Unknown is initial default; magnetic field is no value (—)
        XCTAssertTrue(app.staticTexts["Unknown"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Magnetic field: —"].exists)
        element("sensor_status_ok_button").tap()
        XCTAssertFalse(element("sensor_status_dialog").waitForExistence(timeout: 2))
    }

    func testSensorStatusDialogReportsConfiguredAccuracy() {
        app.terminate()
        app.launchArguments = [
            "--ui-test-mode",
            "--reset-settings",
            "--sim-accuracy", "low",
            "--sim-magnetic", "48",
            "--sim-location", "52.52,13.405",
            "--ui-initial-true-north",
        ]
        app.launch()
        waitUntilCompassIsDisplayed()

        // Wait out 1s accuracy debounce; auto-show dialog may already open since LOW is a warning.
        Thread.sleep(forTimeInterval: 1.4)
        if !element("sensor_status_dialog").waitForExistence(timeout: 2) {
            element("sensor_status_button").tap()
            XCTAssertTrue(element("sensor_status_dialog").waitForExistence(timeout: 5))
        }

        // Auto-show dialog should have appeared or manual tap opens it; assert low accuracy text
        XCTAssertTrue(element("sensor_accuracy_text").waitForExistence(timeout: 3))
        XCTAssertEqual("Low accuracy", element("sensor_accuracy_text").label)
        XCTAssertTrue(app.staticTexts["Magnetic field: 48\u{00A0}µT"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Expected here:'")).firstMatch.exists)

        if element("sensor_status_ok_button").exists {
            element("sensor_status_ok_button").tap()
        }
    }

    func testMagneticFieldStrengthHiddenByDefaultAndShownWhenEnabledInSettings() {
        app.terminate()
        app.launchArguments = ["--ui-test-mode", "--reset-settings", "--sim-magnetic", "48"]
        app.launch()
        waitUntilCompassIsDisplayed()

        XCTAssertFalse(element("magnetic_field_strength").exists)

        openSettings()
        scrollAndTap("settings_magnetic_field_strength_switch")
        navigateBack()
        waitUntilCompassIsDisplayed()

        let readout = element("magnetic_field_strength")
        XCTAssertTrue(readout.waitForExistence(timeout: 5))
        let value = readout.label + " " + (readout.value as? String ?? "")
        XCTAssertTrue(value.contains("48") || (readout.value as? String ?? "").contains("48"))
    }

    func testTrueNorthToggleButtonTogglesTrueNorthSharedWithSettings() {
        app.terminate()
        app.launchArguments = ["--ui-test-mode", "--reset-settings", "--sim-location", "52.52,13.405"]
        app.launch()
        waitUntilCompassIsDisplayed()

        let toggle = element("true_north_toggle_button")
        XCTAssertEqual("Off", toggle.value as? String ?? "")

        toggle.tap()
        XCTAssertEqual("On", toggle.value as? String ?? "")
        // Wait for simulated location to arrive, then verify corner location status does not show error
        Thread.sleep(forTimeInterval: 0.4)

        // Turn it off from Settings and confirm toggle reflects it on return
        openSettings()
        scrollAndTap("settings_true_north_switch")
        navigateBack()
        waitUntilCompassIsDisplayed()
        XCTAssertEqual("Off", element("true_north_toggle_button").value as? String ?? "")
    }

    func testNavigatingToSettingsAndBackShowsCompassScreenAgain() {
        openSettings()
        navigateBack()
        XCTAssertTrue(element("compass_rose").waitForExistence(timeout: 5))
        XCTAssertTrue(element("top_bar_title").exists)
    }

    func testChangingNightModeUpdatesSelectedTheme() {
        openSettings()
        scrollAndTap("settings_night_mode_row")
        XCTAssertTrue(element("night_mode_option_dark").waitForExistence(timeout: 5))
        element("night_mode_option_dark").tap()
        XCTAssertTrue(app.staticTexts["Dark"].waitForExistence(timeout: 3))

        scrollAndTap("settings_night_mode_row")
        XCTAssertTrue(element("night_mode_option_follow_system").waitForExistence(timeout: 5))
        element("night_mode_option_follow_system").tap()
        XCTAssertTrue(app.staticTexts["Follow system"].waitForExistence(timeout: 3))
    }

    func testNavigatingToLicenseShowsGplLicenseTextAndBackReturnsToSettings() {
        openSettings()
        scrollAndTap("settings_license_row")
        XCTAssertTrue(element("license_screen_title").waitForExistence(timeout: 5))
        XCTAssertEqual("GNU GPLv3", element("license_screen_title").label)
        XCTAssertTrue(element("license_screen_content").waitForExistence(timeout: 5))
        let content = element("license_screen_content").label
        XCTAssertTrue(content.contains("GNU GENERAL PUBLIC LICENSE"))

        navigateBack()
        XCTAssertTrue(element("settings_title").waitForExistence(timeout: 5))
    }

    func testNavigatingToThirdPartyLicenseShowsApacheLicenseForMaterialSymbols() {
        openSettings()
        scrollAndTap("settings_third_party_licenses_row")
        XCTAssertTrue(element("third_party_licenses_title").waitForExistence(timeout: 5))

        let materialRow = app.buttons["Material Symbols"].firstMatch
        var attempts = 0
        while !materialRow.isHittable && attempts < 12 {
            gentleScrollUp()
            attempts += 1
        }
        XCTAssertTrue(materialRow.waitForExistence(timeout: 5))
        materialRow.tap()

        XCTAssertTrue(element("license_screen_title").waitForExistence(timeout: 5))
        XCTAssertEqual("Material Symbols", element("license_screen_title").label)
        XCTAssertTrue(element("license_screen_content").label.contains("Apache License"))

        navigateBack()
        XCTAssertTrue(element("third_party_licenses_title").waitForExistence(timeout: 5))
    }

    func testAllSettingsSwitchesToggle() {
        openSettings()
        // Toggle haptic feedback, sighting mode, and sensor warnings
        let haptic = element("settings_haptic_feedback_switch")
        XCTAssertTrue(haptic.waitForExistence(timeout: 5))
        haptic.tap()

        let sighting = element("settings_sighting_mode_switch")
        XCTAssertTrue(sighting.waitForExistence(timeout: 5))
        sighting.tap()

        let warnings = element("settings_sensor_status_warnings_switch")
        XCTAssertTrue(warnings.waitForExistence(timeout: 5))
        warnings.tap()
    }

    func testOrientationLockButtonTogglesState() {
        let lockButton = element("orientation_lock_button")
        XCTAssertEqual("Off", lockButton.value as? String ?? "")
        lockButton.tap()
        XCTAssertEqual("On", lockButton.value as? String ?? "")
    }
}
