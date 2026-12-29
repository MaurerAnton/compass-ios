// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - AppViewModelTest.kt

import XCTest
import Combine
@testable import CompassCore

/// In-memory test double matching upstream `FakeSettingsRepository`.
final class FakeSettingsRepository: SettingsRepository {
    private let trueNorthSubject: CurrentValueSubject<Bool, Never>
    private let hapticFeedbackSubject: CurrentValueSubject<Bool, Never>
    private let screenOrientationLockedSubject: CurrentValueSubject<Bool, Never>
    private let sightingModeSubject: CurrentValueSubject<Bool, Never>
    private let autoShowSubject: CurrentValueSubject<Bool, Never>
    private let showFieldSubject: CurrentValueSubject<Bool, Never>
    private let nightModeSubject: CurrentValueSubject<AppNightMode, Never>
    private let accessLocationPermissionRequestedSubject: CurrentValueSubject<Bool, Never>

    var nightModeWritten = false
    var writtenNightMode: AppNightMode?

    init(
        trueNorth: Bool = true,
        hapticFeedback: Bool = true,
        screenOrientationLocked: Bool = true,
        sightingMode: Bool = true,
        autoShowSensorStatusDialogEnabled: Bool = true,
        showMagneticFieldStrength: Bool = false,
        nightMode: AppNightMode = .followSystem,
        accessLocationPermissionRequested: Bool = false
    ) {
        self.trueNorthSubject = CurrentValueSubject(trueNorth)
        self.hapticFeedbackSubject = CurrentValueSubject(hapticFeedback)
        self.screenOrientationLockedSubject = CurrentValueSubject(screenOrientationLocked)
        self.sightingModeSubject = CurrentValueSubject(sightingMode)
        self.autoShowSubject = CurrentValueSubject(autoShowSensorStatusDialogEnabled)
        self.showFieldSubject = CurrentValueSubject(showMagneticFieldStrength)
        self.nightModeSubject = CurrentValueSubject(nightMode)
        self.accessLocationPermissionRequestedSubject = CurrentValueSubject(accessLocationPermissionRequested)
    }

    var trueNorthPublisher: AnyPublisher<Bool, Never> { trueNorthSubject.eraseToAnyPublisher() }
    var hapticFeedbackPublisher: AnyPublisher<Bool, Never> { hapticFeedbackSubject.eraseToAnyPublisher() }
    var screenOrientationLockedPublisher: AnyPublisher<Bool, Never> { screenOrientationLockedSubject.eraseToAnyPublisher() }
    var sightingModePublisher: AnyPublisher<Bool, Never> { sightingModeSubject.eraseToAnyPublisher() }
    var autoShowSensorStatusDialogEnabledPublisher: AnyPublisher<Bool, Never> { autoShowSubject.eraseToAnyPublisher() }
    var showMagneticFieldStrengthPublisher: AnyPublisher<Bool, Never> { showFieldSubject.eraseToAnyPublisher() }
    var nightModePublisher: AnyPublisher<AppNightMode, Never> { nightModeSubject.eraseToAnyPublisher() }
    var accessLocationPermissionRequestedPublisher: AnyPublisher<Bool, Never> { accessLocationPermissionRequestedSubject.eraseToAnyPublisher() }

    func getTrueNorth() -> Bool { trueNorthSubject.value }
    func setTrueNorth(_ trueNorth: Bool) { trueNorthSubject.send(trueNorth) }

    func getHapticFeedback() -> Bool { hapticFeedbackSubject.value }
    func setHapticFeedback(_ hapticFeedback: Bool) { hapticFeedbackSubject.send(hapticFeedback) }

    func getScreenOrientationLocked() -> Bool { screenOrientationLockedSubject.value }
    func setScreenOrientationLocked(_ locked: Bool) { screenOrientationLockedSubject.send(locked) }

    func getSightingMode() -> Bool { sightingModeSubject.value }
    func setSightingMode(_ enabled: Bool) { sightingModeSubject.send(enabled) }

    func getAutoShowSensorStatusDialogEnabled() -> Bool { autoShowSubject.value }
    func setAutoShowSensorStatusDialogEnabled(_ enabled: Bool) { autoShowSubject.send(enabled) }

    func getShowMagneticFieldStrength() -> Bool { showFieldSubject.value }
    func setShowMagneticFieldStrength(_ enabled: Bool) { showFieldSubject.send(enabled) }

    func getNightMode() -> AppNightMode { nightModeSubject.value }
    func setNightMode(_ nightMode: AppNightMode) {
        nightModeWritten = true
        writtenNightMode = nightMode
        nightModeSubject.send(nightMode)
    }

    func getAccessLocationPermissionRequested() -> Bool { accessLocationPermissionRequestedSubject.value }
    func setAccessLocationPermissionRequested(_ requested: Bool) { accessLocationPermissionRequestedSubject.send(requested) }
}

final class AppViewModelTests: XCTestCase {
    private let debounce: TimeInterval = 1.0

    func testInitialStateLoadsFromSettings() {
        let settings = FakeSettingsRepository(nightMode: .yes)
        let viewModel = AppViewModel(settingsRepository: settings, scheduler: ManualDebounceScheduler())
        XCTAssertEqual(.yes, viewModel.nightMode)
    }

    func testSetNightModeUpdatesProperty() {
        let viewModel = AppViewModel(settingsRepository: FakeSettingsRepository(), scheduler: ManualDebounceScheduler())
        viewModel.setNightMode(.no)
        XCTAssertEqual(.no, viewModel.nightMode)
    }

    func testNightModePersistedToSettingsAfterDebounce() {
        let settings = FakeSettingsRepository()
        let scheduler = ManualDebounceScheduler()
        let viewModel = AppViewModel(settingsRepository: settings, scheduler: scheduler)

        viewModel.setNightMode(.yes)
        scheduler.advance(by: debounce + 0.001)

        XCTAssertEqual(.yes, settings.writtenNightMode)
    }

    func testInitialValueNotPersistedToSettings() {
        let settings = FakeSettingsRepository()
        let scheduler = ManualDebounceScheduler()
        _ = AppViewModel(settingsRepository: settings, scheduler: scheduler)

        scheduler.advance(by: debounce + 0.001)

        XCTAssertFalse(settings.nightModeWritten)
    }

    func testRapidNightModeChangesOnlyPersistLastValue() {
        let settings = FakeSettingsRepository()
        let scheduler = ManualDebounceScheduler()
        let viewModel = AppViewModel(settingsRepository: settings, scheduler: scheduler)

        viewModel.setNightMode(.yes)
        scheduler.advance(by: 0.5)
        XCTAssertFalse(settings.nightModeWritten)

        viewModel.setNightMode(.no)
        scheduler.advance(by: debounce + 0.001)

        XCTAssertTrue(settings.nightModeWritten)
        XCTAssertEqual(.no, settings.writtenNightMode)
    }
}
