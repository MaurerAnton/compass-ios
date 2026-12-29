// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - DataStoreSettingsRepository.kt

import Foundation
import Combine

/// UserDefaults-backed implementation of `SettingsRepository` mirroring all upstream defaults:
/// - `trueNorth`: false
/// - `hapticFeedback`: true
/// - `screenOrientationLocked`: false
/// - `sightingMode`: true
/// - `autoShowSensorStatusDialogEnabled`: true
/// - `showMagneticFieldStrength`: false
/// - `nightMode`: follow_system
/// - `accessLocationPermissionRequested`: false
public final class UserDefaultsSettingsRepository: SettingsRepository {
    private let defaults: UserDefaults
    private let lock = NSLock()

    private let trueNorthSubject: CurrentValueSubject<Bool, Never>
    private let hapticFeedbackSubject: CurrentValueSubject<Bool, Never>
    private let screenOrientationLockedSubject: CurrentValueSubject<Bool, Never>
    private let sightingModeSubject: CurrentValueSubject<Bool, Never>
    private let autoShowSensorStatusDialogEnabledSubject: CurrentValueSubject<Bool, Never>
    private let showMagneticFieldStrengthSubject: CurrentValueSubject<Bool, Never>
    private let nightModeSubject: CurrentValueSubject<AppNightMode, Never>
    private let accessLocationPermissionRequestedSubject: CurrentValueSubject<Bool, Never>

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let hasTrueNorth = defaults.object(forKey: PreferenceConstants.trueNorth) != nil
        let initialTrueNorth = hasTrueNorth ? defaults.bool(forKey: PreferenceConstants.trueNorth) : false

        let hasHaptic = defaults.object(forKey: PreferenceConstants.hapticFeedback) != nil
        let initialHaptic = hasHaptic ? defaults.bool(forKey: PreferenceConstants.hapticFeedback) : true

        let hasOrientation = defaults.object(forKey: PreferenceConstants.screenOrientationLocked) != nil
        let initialOrientation = hasOrientation ? defaults.bool(forKey: PreferenceConstants.screenOrientationLocked) : false

        let hasSighting = defaults.object(forKey: PreferenceConstants.sightingMode) != nil
        let initialSighting = hasSighting ? defaults.bool(forKey: PreferenceConstants.sightingMode) : true

        let hasAutoShow = defaults.object(forKey: PreferenceConstants.autoShowSensorStatusDialog) != nil
        let initialAutoShow = hasAutoShow ? defaults.bool(forKey: PreferenceConstants.autoShowSensorStatusDialog) : true

        let hasShowField = defaults.object(forKey: PreferenceConstants.showMagneticFieldStrength) != nil
        let initialShowField = hasShowField ? defaults.bool(forKey: PreferenceConstants.showMagneticFieldStrength) : false

        let storedNightMode = defaults.string(forKey: PreferenceConstants.nightMode)
            ?? PreferenceConstants.nightModeValueFollowSystem
        let initialNightMode = AppNightMode.forPreferenceValue(storedNightMode)

        let hasPermRequested = defaults.object(forKey: PreferenceConstants.accessLocationPermissionRequested) != nil
        let initialPermRequested = hasPermRequested ? defaults.bool(forKey: PreferenceConstants.accessLocationPermissionRequested) : false

        self.trueNorthSubject = CurrentValueSubject(initialTrueNorth)
        self.hapticFeedbackSubject = CurrentValueSubject(initialHaptic)
        self.screenOrientationLockedSubject = CurrentValueSubject(initialOrientation)
        self.sightingModeSubject = CurrentValueSubject(initialSighting)
        self.autoShowSensorStatusDialogEnabledSubject = CurrentValueSubject(initialAutoShow)
        self.showMagneticFieldStrengthSubject = CurrentValueSubject(initialShowField)
        self.nightModeSubject = CurrentValueSubject(initialNightMode)
        self.accessLocationPermissionRequestedSubject = CurrentValueSubject(initialPermRequested)
    }

    // MARK: - trueNorth

    public var trueNorthPublisher: AnyPublisher<Bool, Never> {
        trueNorthSubject.eraseToAnyPublisher()
    }

    public func getTrueNorth() -> Bool {
        trueNorthSubject.value
    }

    public func setTrueNorth(_ trueNorth: Bool) {
        lock.lock()
        defaults.set(trueNorth, forKey: PreferenceConstants.trueNorth)
        lock.unlock()
        trueNorthSubject.send(trueNorth)
    }

    // MARK: - hapticFeedback

    public var hapticFeedbackPublisher: AnyPublisher<Bool, Never> {
        hapticFeedbackSubject.eraseToAnyPublisher()
    }

    public func getHapticFeedback() -> Bool {
        hapticFeedbackSubject.value
    }

    public func setHapticFeedback(_ hapticFeedback: Bool) {
        lock.lock()
        defaults.set(hapticFeedback, forKey: PreferenceConstants.hapticFeedback)
        lock.unlock()
        hapticFeedbackSubject.send(hapticFeedback)
    }

    // MARK: - screenOrientationLocked

    public var screenOrientationLockedPublisher: AnyPublisher<Bool, Never> {
        screenOrientationLockedSubject.eraseToAnyPublisher()
    }

    public func getScreenOrientationLocked() -> Bool {
        screenOrientationLockedSubject.value
    }

    public func setScreenOrientationLocked(_ locked: Bool) {
        lock.lock()
        defaults.set(locked, forKey: PreferenceConstants.screenOrientationLocked)
        lock.unlock()
        screenOrientationLockedSubject.send(locked)
    }

    // MARK: - sightingMode

    public var sightingModePublisher: AnyPublisher<Bool, Never> {
        sightingModeSubject.eraseToAnyPublisher()
    }

    public func getSightingMode() -> Bool {
        sightingModeSubject.value
    }

    public func setSightingMode(_ enabled: Bool) {
        lock.lock()
        defaults.set(enabled, forKey: PreferenceConstants.sightingMode)
        lock.unlock()
        sightingModeSubject.send(enabled)
    }

    // MARK: - autoShowSensorStatusDialogEnabled

    public var autoShowSensorStatusDialogEnabledPublisher: AnyPublisher<Bool, Never> {
        autoShowSensorStatusDialogEnabledSubject.eraseToAnyPublisher()
    }

    public func getAutoShowSensorStatusDialogEnabled() -> Bool {
        autoShowSensorStatusDialogEnabledSubject.value
    }

    public func setAutoShowSensorStatusDialogEnabled(_ enabled: Bool) {
        lock.lock()
        defaults.set(enabled, forKey: PreferenceConstants.autoShowSensorStatusDialog)
        lock.unlock()
        autoShowSensorStatusDialogEnabledSubject.send(enabled)
    }

    // MARK: - showMagneticFieldStrength

    public var showMagneticFieldStrengthPublisher: AnyPublisher<Bool, Never> {
        showMagneticFieldStrengthSubject.eraseToAnyPublisher()
    }

    public func getShowMagneticFieldStrength() -> Bool {
        showMagneticFieldStrengthSubject.value
    }

    public func setShowMagneticFieldStrength(_ enabled: Bool) {
        lock.lock()
        defaults.set(enabled, forKey: PreferenceConstants.showMagneticFieldStrength)
        lock.unlock()
        showMagneticFieldStrengthSubject.send(enabled)
    }

    // MARK: - nightMode

    public var nightModePublisher: AnyPublisher<AppNightMode, Never> {
        nightModeSubject.eraseToAnyPublisher()
    }

    public func getNightMode() -> AppNightMode {
        nightModeSubject.value
    }

    public func setNightMode(_ nightMode: AppNightMode) {
        lock.lock()
        defaults.set(nightMode.preferenceValue, forKey: PreferenceConstants.nightMode)
        lock.unlock()
        nightModeSubject.send(nightMode)
    }

    // MARK: - accessLocationPermissionRequested

    public var accessLocationPermissionRequestedPublisher: AnyPublisher<Bool, Never> {
        accessLocationPermissionRequestedSubject.eraseToAnyPublisher()
    }

    public func getAccessLocationPermissionRequested() -> Bool {
        accessLocationPermissionRequestedSubject.value
    }

    public func setAccessLocationPermissionRequested(_ requested: Bool) {
        lock.lock()
        defaults.set(requested, forKey: PreferenceConstants.accessLocationPermissionRequested)
        lock.unlock()
        accessLocationPermissionRequestedSubject.send(requested)
    }

    /// Clears all stored preference keys back to defaults.
    public func resetAll() {
        lock.lock()
        defaults.removeObject(forKey: PreferenceConstants.trueNorth)
        defaults.removeObject(forKey: PreferenceConstants.hapticFeedback)
        defaults.removeObject(forKey: PreferenceConstants.screenOrientationLocked)
        defaults.removeObject(forKey: PreferenceConstants.sightingMode)
        defaults.removeObject(forKey: PreferenceConstants.autoShowSensorStatusDialog)
        defaults.removeObject(forKey: PreferenceConstants.showMagneticFieldStrength)
        defaults.removeObject(forKey: PreferenceConstants.nightMode)
        defaults.removeObject(forKey: PreferenceConstants.accessLocationPermissionRequested)
        lock.unlock()

        trueNorthSubject.send(false)
        hapticFeedbackSubject.send(true)
        screenOrientationLockedSubject.send(false)
        sightingModeSubject.send(true)
        autoShowSensorStatusDialogEnabledSubject.send(true)
        showMagneticFieldStrengthSubject.send(false)
        nightModeSubject.send(.followSystem)
        accessLocationPermissionRequestedSubject.send(false)
    }
}
