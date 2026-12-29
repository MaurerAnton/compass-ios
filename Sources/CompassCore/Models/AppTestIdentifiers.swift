// SPDX-License-Identifier: GPL-3.0-only
// Accessibility and UI test identifiers matching upstream TestConstants.kt and extended for all controls.

import Foundation

public enum AppTestIdentifiers {
    // Upstream TestConstants
    public static let compassRose = "compass_rose"
    public static let compassStrip = "compass_strip"
    public static let sensorStatusButton = "sensor_status_button"
    public static let sensorAccuracyText = "sensor_accuracy_text"
    public static let trueNorthToggleButton = "true_north_toggle_button"
    public static let magneticFieldStrength = "magnetic_field_strength"

    // Compass screen controls
    public static let topBarTitle = "top_bar_title"
    public static let orientationLockButton = "orientation_lock_button"
    public static let settingsButton = "settings_button"
    public static let holdLevelHint = "hold_level_hint"
    public static let locationReloadButton = "location_reload_button"
    public static let locationStatusText = "location_status_text"
    public static let sensorStatusDialog = "sensor_status_dialog"
    public static let sensorStatusOkButton = "sensor_status_ok_button"
    public static let errorDialogOkButton = "error_dialog_ok_button"

    // Settings screen controls
    public static let settingsTitle = "settings_title"
    public static let navigateBackButton = "navigate_back_button"
    public static let settingsTrueNorthSwitch = "settings_true_north_switch"
    public static let settingsHapticFeedbackSwitch = "settings_haptic_feedback_switch"
    public static let settingsSightingModeSwitch = "settings_sighting_mode_switch"
    public static let settingsSensorStatusWarningsSwitch = "settings_sensor_status_warnings_switch"
    public static let settingsMagneticFieldStrengthSwitch = "settings_magnetic_field_strength_switch"
    public static let settingsNightModeRow = "settings_night_mode_row"
    public static let settingsAuthorRow = "settings_author_row"
    public static let settingsLicenseRow = "settings_license_row"
    public static let settingsThirdPartyLicensesRow = "settings_third_party_licenses_row"
    public static let settingsSourceCodeRow = "settings_source_code_row"
    public static let settingsVersionRow = "settings_version_row"
    public static let nightModeOptionFollowSystem = "night_mode_option_follow_system"
    public static let nightModeOptionLight = "night_mode_option_light"
    public static let nightModeOptionDark = "night_mode_option_dark"
    public static let nightModeDialogCancelButton = "night_mode_dialog_cancel_button"

    // License screens
    public static let licenseScreenTitle = "license_screen_title"
    public static let licenseScreenContent = "license_screen_content"
    public static let thirdPartyLicensesTitle = "third_party_licenses_title"
    public static let thirdPartyLicensesList = "third_party_licenses_list"
}
