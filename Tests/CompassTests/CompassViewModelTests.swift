// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassViewModelTest.kt

import XCTest
import Combine
@testable import CompassCore

final class CompassViewModelTests: XCTestCase {
    private let debounce: TimeInterval = 1.0
    private let sensorAccuracyDebounce: TimeInterval = 1.0

    private var fakeSettings: FakeSettingsRepository!
    private var scheduler: ManualDebounceScheduler!
    private var viewModel: CompassViewModel!

    override func setUp() {
        super.setUp()
        fakeSettings = FakeSettingsRepository()
        scheduler = ManualDebounceScheduler()
        viewModel = CompassViewModel(settingsRepository: fakeSettings, scheduler: scheduler)
    }

    // MARK: - Initial state

    func testInitialCompassReading() {
        XCTAssertEqual(.initial, viewModel.compassReading)
    }

    func testInitialSensorAccuracy() {
        XCTAssertEqual(.unknown, viewModel.sensorAccuracy)
    }

    func testInitialShouldAutoShowSensorStatusDialog() {
        XCTAssertFalse(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testInitialLocation() {
        XCTAssertNil(viewModel.location)
    }

    func testInitialLocationStatus() {
        XCTAssertEqual(.notPresent, viewModel.locationStatus)
    }

    // MARK: - Settings loaded from repository on init

    func testTrueNorthLoadedFromSettings() {
        XCTAssertTrue(viewModel.trueNorth)
    }

    func testHapticFeedbackLoadedFromSettings() {
        XCTAssertTrue(viewModel.hapticFeedback)
    }

    func testScreenOrientationLockedLoadedFromSettings() {
        XCTAssertTrue(viewModel.screenOrientationLocked)
    }

    func testSightingModeLoadedFromSettings() {
        let settings = FakeSettingsRepository(sightingMode: false)
        let customVM = CompassViewModel(settingsRepository: settings, scheduler: scheduler)
        XCTAssertFalse(customVM.sightingMode)
    }

    func testAutoShowSensorStatusDialogEnabledLoadedFromSettings() {
        let settings = FakeSettingsRepository(autoShowSensorStatusDialogEnabled: false)
        let customVM = CompassViewModel(settingsRepository: settings, scheduler: scheduler)
        XCTAssertFalse(customVM.autoShowSensorStatusDialogEnabled)
    }

    func testShowMagneticFieldStrengthLoadedFromSettings() {
        let settings = FakeSettingsRepository(showMagneticFieldStrength: true)
        let customVM = CompassViewModel(settingsRepository: settings, scheduler: scheduler)
        XCTAssertTrue(customVM.showMagneticFieldStrength)
    }

    // MARK: - Setters update properties immediately

    func testSetDeviceRotationUpdatesCompassReading() {
        viewModel.setDeviceRotation(makeRotationMatrix(yawDegrees: 90))
        let reading = viewModel.compassReading
        XCTAssertEqual(.rose, reading.regime)
        XCTAssertEqual(90.0, reading.azimuth.degrees, accuracy: 0.5)
    }

    func testSetDeviceRotationFaceDownSelectsHintRegime() {
        viewModel.setDeviceRotation(makeRotationMatrix(pitchDegrees: 180))
        XCTAssertEqual(.hint, viewModel.compassReading.regime)
    }

    func testSetSensorAccuracyUpdatesAfterDebounce() {
        viewModel.setSensorAccuracy(.high)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertEqual(.high, viewModel.sensorAccuracy)
    }

    // MARK: - Sensor accuracy is debounced

    func testTransientAccuracyBlipNeverReachesSensorAccuracy() {
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce - 0.001)
        viewModel.setSensorAccuracy(.high)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertEqual(.high, viewModel.sensorAccuracy)
    }

    // MARK: - Auto-show sensor status dialog

    func testDroppingBelowHighAutoShowsSensorStatusDialog() {
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertTrue(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testMediumAccuracyAlsoAutoShowsSensorStatusDialog() {
        viewModel.setSensorAccuracy(.medium)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertTrue(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testOnSensorStatusDialogAutoShownResetsFlag() {
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        viewModel.onSensorStatusDialogAutoShown()
        XCTAssertFalse(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testTransientAccuracyBlipDoesNotAutoShowSensorStatusDialog() {
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce - 0.001)
        viewModel.setSensorAccuracy(.high)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertFalse(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testOscillatingBetweenWarningLevelsOnlyAutoShowsOnce() {
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        viewModel.onSensorStatusDialogAutoShown()

        viewModel.setSensorAccuracy(.medium)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        viewModel.setSensorAccuracy(.unreliable)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)

        XCTAssertFalse(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testRecoveringToHighRearmsAutoShowForNextDrop() {
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        viewModel.onSensorStatusDialogAutoShown()

        viewModel.setSensorAccuracy(.high)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        viewModel.setSensorAccuracy(.medium)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)

        XCTAssertTrue(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testHighAccuracyNeverAutoShowsSensorStatusDialog() {
        viewModel.setSensorAccuracy(.high)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertFalse(viewModel.shouldAutoShowSensorStatusDialog)
    }

    // MARK: - Location permission request due logic

    func testLocationPermissionRequestIsDueOncePerAppStart() {
        XCTAssertTrue(viewModel.consumeLocationPermissionRequest())
        XCTAssertFalse(viewModel.consumeLocationPermissionRequest())
    }

    func testSwitchingTrueNorthOnMakesLocationPermissionRequestDueAgain() {
        _ = viewModel.consumeLocationPermissionRequest()
        viewModel.setTrueNorth(false)
        viewModel.setTrueNorth(true)
        XCTAssertTrue(viewModel.consumeLocationPermissionRequest())
        XCTAssertFalse(viewModel.consumeLocationPermissionRequest())
    }

    func testKeepingTrueNorthOnDoesNotMakeLocationPermissionRequestDue() {
        _ = viewModel.consumeLocationPermissionRequest()
        viewModel.setTrueNorth(true)
        XCTAssertFalse(viewModel.consumeLocationPermissionRequest())
    }

    // MARK: - Setters update properties

    func testSetTrueNorthUpdatesProperty() {
        viewModel.setTrueNorth(false)
        XCTAssertFalse(viewModel.trueNorth)
    }

    func testSetHapticFeedbackUpdatesProperty() {
        viewModel.setHapticFeedback(false)
        XCTAssertFalse(viewModel.hapticFeedback)
    }

    func testSetScreenOrientationLockedUpdatesProperty() {
        viewModel.setScreenOrientationLocked(false)
        XCTAssertFalse(viewModel.screenOrientationLocked)
    }

    func testSetSightingModeUpdatesProperty() {
        viewModel.setSightingMode(false)
        XCTAssertFalse(viewModel.sightingMode)
    }

    func testSetAutoShowSensorStatusDialogEnabledUpdatesProperty() {
        viewModel.setAutoShowSensorStatusDialogEnabled(false)
        XCTAssertFalse(viewModel.autoShowSensorStatusDialogEnabled)
    }

    // MARK: - Sighting mode setting affects regime selection

    func testSightingModeDisabledKeepsRoseWhenUpright() {
        viewModel.setSightingMode(false)
        viewModel.setDeviceRotation(makeRotationMatrix(pitchDegrees: 90))
        XCTAssertEqual(.rose, viewModel.compassReading.regime)
    }

    func testSightingModeEnabledEntersSightingWhenUpright() {
        viewModel.setDeviceRotation(makeRotationMatrix(pitchDegrees: 90))
        XCTAssertEqual(.sighting, viewModel.compassReading.regime)
    }

    // MARK: - Auto-show dialog setting gates popup

    func testAutoShowSensorStatusDialogDisabledSuppressesPopup() {
        viewModel.setAutoShowSensorStatusDialogEnabled(false)
        viewModel.setSensorAccuracy(.low)
        scheduler.advance(by: sensorAccuracyDebounce + 0.001)
        XCTAssertFalse(viewModel.shouldAutoShowSensorStatusDialog)
    }

    func testSetShowMagneticFieldStrengthUpdatesProperty() {
        viewModel.setShowMagneticFieldStrength(true)
        XCTAssertTrue(viewModel.showMagneticFieldStrength)
    }

    // MARK: - Magnetic field strength

    func testMagneticFieldStrengthIsNilUntilFirstSample() {
        XCTAssertNil(viewModel.magneticFieldStrength)
    }

    func testMagneticFieldStrengthIsMagnitudeOfFirstSampleThenSmoothed() {
        viewModel.setMagneticField([30, 40, 0])
        XCTAssertEqual(50.0, viewModel.magneticFieldStrength ?? 0, accuracy: 0.001)

        viewModel.setMagneticField([0, 0, 90])
        let strength = viewModel.magneticFieldStrength ?? 0
        XCTAssertTrue(strength > 50.0 && strength < 90.0, "Expected smoothing between 50 and 90, was \(strength)")
    }

    func testExpectedMagneticFieldStrengthIsNilWithoutLocation() {
        XCTAssertNil(viewModel.expectedMagneticFieldStrength)
    }

    func testExpectedMagneticFieldStrengthFollowsLocationRegardlessOfTrueNorth() {
        let berlin = GeoLocation(latitude: 52.52, longitude: 13.405, altitude: 0)
        viewModel.setLocation(berlin)
        XCTAssertNotNil(viewModel.expectedMagneticFieldStrength)

        viewModel.setTrueNorth(false)
        XCTAssertNotNil(viewModel.expectedMagneticFieldStrength)
    }

    func testSetLocationUpdatesProperty() {
        let berlin = GeoLocation(latitude: 52.52, longitude: 13.405, altitude: 0)
        viewModel.setLocation(berlin)
        XCTAssertEqual(berlin, viewModel.location)
    }

    func testSetLocationStatusUpdatesProperty() {
        viewModel.setLocationStatus(.present)
        XCTAssertEqual(.present, viewModel.locationStatus)
    }

    // MARK: - Settings persistence after debounce

    func testTrueNorthIsPersistedToSettingsAfterDebounce() {
        viewModel.setTrueNorth(false)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertFalse(fakeSettings.getTrueNorth())
    }

    func testHapticFeedbackIsPersistedToSettingsAfterDebounce() {
        viewModel.setHapticFeedback(false)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertFalse(fakeSettings.getHapticFeedback())
    }

    func testScreenOrientationLockedIsPersistedToSettingsAfterDebounce() {
        viewModel.setScreenOrientationLocked(false)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertFalse(fakeSettings.getScreenOrientationLocked())
    }

    func testSightingModeIsPersistedToSettingsAfterDebounce() {
        viewModel.setSightingMode(false)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertFalse(fakeSettings.getSightingMode())
    }

    func testAutoShowSensorStatusDialogEnabledIsPersistedToSettingsAfterDebounce() {
        viewModel.setAutoShowSensorStatusDialogEnabled(false)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertFalse(fakeSettings.getAutoShowSensorStatusDialogEnabled())
    }

    func testShowMagneticFieldStrengthIsPersistedToSettingsAfterDebounce() {
        viewModel.setShowMagneticFieldStrength(true)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertTrue(fakeSettings.getShowMagneticFieldStrength())
    }

    func testRapidChangesOnlyPersistLastValueAfterDebounce() {
        viewModel.setTrueNorth(false)
        scheduler.advance(by: debounce - 0.001)
        XCTAssertTrue(fakeSettings.getTrueNorth())

        viewModel.setTrueNorth(true)
        scheduler.advance(by: debounce + 0.001)
        XCTAssertTrue(fakeSettings.getTrueNorth())
    }

    // MARK: - True north applies declination & sensor binding integration

    func testTrueNorthWithLocationAppliesMagneticDeclination() {
        let berlin = GeoLocation(
            latitude: 52.52,
            longitude: 13.405,
            altitude: 0,
            timestampMilliseconds: 1_767_225_600_000
        )
        viewModel.setLocation(berlin)
        viewModel.setTrueNorth(true)
        viewModel.setDeviceRotation(makeRotationMatrix(yawDegrees: 90))
        let expectedDecl = MathUtils.getMagneticDeclination(location: berlin)
        XCTAssertEqual(90.0 + expectedDecl, viewModel.compassReading.azimuth.degrees, accuracy: 0.5)
    }

    func testMagneticNorthIgnoresDeclination() {
        let berlin = GeoLocation(
            latitude: 52.52,
            longitude: 13.405,
            altitude: 0,
            timestampMilliseconds: 1_767_225_600_000
        )
        viewModel.setLocation(berlin)
        viewModel.setTrueNorth(false)
        viewModel.setDeviceRotation(makeRotationMatrix(yawDegrees: 90))
        XCTAssertEqual(90.0, viewModel.compassReading.azimuth.degrees, accuracy: 0.5)
    }
}
