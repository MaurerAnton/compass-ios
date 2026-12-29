// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - DataStoreSettingsRepositoryTest.kt

import XCTest
@testable import CompassCore

final class SettingsRepositoryTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var repository: UserDefaultsSettingsRepository!

    override func setUp() {
        super.setUp()
        suiteName = "com.maureranton.compass.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        repository = UserDefaultsSettingsRepository(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        repository = nil
        suiteName = nil
        super.tearDown()
    }

    // MARK: - trueNorth

    func testTrueNorthDefaultIsFalse() {
        XCTAssertFalse(repository.getTrueNorth())
    }

    func testTrueNorthRoundTrip() {
        repository.setTrueNorth(true)
        XCTAssertTrue(repository.getTrueNorth())

        repository.setTrueNorth(false)
        XCTAssertFalse(repository.getTrueNorth())
    }

    // MARK: - hapticFeedback

    func testHapticFeedbackDefaultIsTrue() {
        XCTAssertTrue(repository.getHapticFeedback())
    }

    func testHapticFeedbackRoundTrip() {
        repository.setHapticFeedback(false)
        XCTAssertFalse(repository.getHapticFeedback())

        repository.setHapticFeedback(true)
        XCTAssertTrue(repository.getHapticFeedback())
    }

    // MARK: - screenOrientationLocked

    func testScreenOrientationLockedDefaultIsFalse() {
        XCTAssertFalse(repository.getScreenOrientationLocked())
    }

    func testScreenOrientationLockedRoundTrip() {
        repository.setScreenOrientationLocked(true)
        XCTAssertTrue(repository.getScreenOrientationLocked())

        repository.setScreenOrientationLocked(false)
        XCTAssertFalse(repository.getScreenOrientationLocked())
    }

    // MARK: - sightingMode

    func testSightingModeDefaultIsTrue() {
        XCTAssertTrue(repository.getSightingMode())
    }

    func testSightingModeRoundTrip() {
        repository.setSightingMode(false)
        XCTAssertFalse(repository.getSightingMode())

        repository.setSightingMode(true)
        XCTAssertTrue(repository.getSightingMode())
    }

    // MARK: - autoShowSensorStatusDialogEnabled

    func testAutoShowSensorStatusDialogEnabledDefaultIsTrue() {
        XCTAssertTrue(repository.getAutoShowSensorStatusDialogEnabled())
    }

    func testAutoShowSensorStatusDialogEnabledRoundTrip() {
        repository.setAutoShowSensorStatusDialogEnabled(false)
        XCTAssertFalse(repository.getAutoShowSensorStatusDialogEnabled())

        repository.setAutoShowSensorStatusDialogEnabled(true)
        XCTAssertTrue(repository.getAutoShowSensorStatusDialogEnabled())
    }

    // MARK: - showMagneticFieldStrength

    func testShowMagneticFieldStrengthDefaultIsFalse() {
        XCTAssertFalse(repository.getShowMagneticFieldStrength())
    }

    func testShowMagneticFieldStrengthRoundTrip() {
        repository.setShowMagneticFieldStrength(true)
        XCTAssertTrue(repository.getShowMagneticFieldStrength())

        repository.setShowMagneticFieldStrength(false)
        XCTAssertFalse(repository.getShowMagneticFieldStrength())
    }

    // MARK: - nightMode

    func testNightModeDefaultIsFollowSystem() {
        XCTAssertEqual(.followSystem, repository.getNightMode())
    }

    func testNightModeRoundTripFollowSystem() {
        repository.setNightMode(.followSystem)
        XCTAssertEqual(.followSystem, repository.getNightMode())
    }

    func testNightModeRoundTripNo() {
        repository.setNightMode(.no)
        XCTAssertEqual(.no, repository.getNightMode())
    }

    func testNightModeRoundTripYes() {
        repository.setNightMode(.yes)
        XCTAssertEqual(.yes, repository.getNightMode())
    }

    func testNightModeSupportsAllEntries() {
        for entry in AppNightMode.allCases {
            repository.setNightMode(entry)
            XCTAssertEqual(entry, repository.getNightMode())
        }
    }

    // MARK: - accessLocationPermissionRequested

    func testAccessLocationPermissionRequestedDefaultIsFalse() {
        XCTAssertFalse(repository.getAccessLocationPermissionRequested())
    }

    func testAccessLocationPermissionRequestedRoundTrip() {
        repository.setAccessLocationPermissionRequested(true)
        XCTAssertTrue(repository.getAccessLocationPermissionRequested())

        repository.setAccessLocationPermissionRequested(false)
        XCTAssertFalse(repository.getAccessLocationPermissionRequested())
    }

    // MARK: - Persistence across repository re-instantiation

    func testPreferencesPersistAcrossRepositoryInstances() {
        repository.setTrueNorth(true)
        repository.setHapticFeedback(false)
        repository.setNightMode(.yes)
        repository.setShowMagneticFieldStrength(true)

        let second = UserDefaultsSettingsRepository(defaults: defaults)
        XCTAssertTrue(second.getTrueNorth())
        XCTAssertFalse(second.getHapticFeedback())
        XCTAssertEqual(.yes, second.getNightMode())
        XCTAssertTrue(second.getShowMagneticFieldStrength())
    }
}
