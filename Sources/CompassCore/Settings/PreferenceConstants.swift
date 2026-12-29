// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - PreferenceConstants.kt

import Foundation

/// Preference keys matching upstream `PreferenceConstants`.
public enum PreferenceConstants {
    public static let trueNorth = "true_north"
    public static let hapticFeedback = "haptic_feedback"
    public static let screenOrientationLocked = "screen_orientation_locked"
    public static let sightingMode = "sighting_mode"
    public static let autoShowSensorStatusDialog = "auto_show_sensor_status_dialog"
    public static let showMagneticFieldStrength = "show_magnetic_field_strength"
    public static let nightMode = "night_mode"
    public static let nightModeValueFollowSystem = "follow_system"
    public static let nightModeValueNo = "no"
    public static let nightModeValueYes = "yes"
    public static let accessLocationPermissionRequested = "access_location_permission_requested"
}
