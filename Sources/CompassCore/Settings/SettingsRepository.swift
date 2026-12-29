// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - SettingsRepository.kt

import Foundation
import Combine

/// Persistent user preference store mirroring upstream `SettingsRepository`.
public protocol SettingsRepository: AnyObject {
    var trueNorthPublisher: AnyPublisher<Bool, Never> { get }
    func getTrueNorth() -> Bool
    func setTrueNorth(_ trueNorth: Bool)

    var hapticFeedbackPublisher: AnyPublisher<Bool, Never> { get }
    func getHapticFeedback() -> Bool
    func setHapticFeedback(_ hapticFeedback: Bool)

    var screenOrientationLockedPublisher: AnyPublisher<Bool, Never> { get }
    func getScreenOrientationLocked() -> Bool
    func setScreenOrientationLocked(_ locked: Bool)

    var sightingModePublisher: AnyPublisher<Bool, Never> { get }
    func getSightingMode() -> Bool
    func setSightingMode(_ enabled: Bool)

    var autoShowSensorStatusDialogEnabledPublisher: AnyPublisher<Bool, Never> { get }
    func getAutoShowSensorStatusDialogEnabled() -> Bool
    func setAutoShowSensorStatusDialogEnabled(_ enabled: Bool)

    var showMagneticFieldStrengthPublisher: AnyPublisher<Bool, Never> { get }
    func getShowMagneticFieldStrength() -> Bool
    func setShowMagneticFieldStrength(_ enabled: Bool)

    var nightModePublisher: AnyPublisher<AppNightMode, Never> { get }
    func getNightMode() -> AppNightMode
    func setNightMode(_ nightMode: AppNightMode)

    var accessLocationPermissionRequestedPublisher: AnyPublisher<Bool, Never> { get }
    func getAccessLocationPermissionRequested() -> Bool
    func setAccessLocationPermissionRequested(_ requested: Bool)
}
