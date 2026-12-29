# Feature & Source Parity Matrix

<!-- SPDX-License-Identifier: GPL-3.0-only -->

This document maps every upstream Android source file, class, UI component, setting, and test from **Kr0oked/Compass** (commit `70596a8`) to its native iOS Swift counterpart.

## 1. Upstream Metadata

- **Upstream Repository**: https://github.com/Kr0oked/Compass
- **Upstream Commit**: `70596a8`
- **Upstream License**: `GPL-3.0-only`
- **Target License**: `GPL-3.0-only`
- **Upstream Version**: `2.3.1` (versionCode 38)
- **iOS Bundle Identifier**: `com.maureranton.compass`
- **iOS Deployment Target**: iOS 16.0
- **iOS Architecture**: Universal (`arm64` Release unsigned IPA)

## 2. Core Models & Math Parity (`CompassCore`)

| Upstream Android File | iOS Swift Counterpart | Notes |
|---|---|---|
| `data/Azimuth.kt` | `Sources/CompassCore/Models/Azimuth.swift` | Normalized `[0, 360)` float32 angle, rounded integer degrees, 16-point cardinal sector, `+`/`-`/`Comparable`, shortest angular delta |
| `data/CardinalDirection.kt` | `Sources/CompassCore/Models/CardinalDirection.swift` | All 16 sectors clockwise from North with full labels and N/E/S/W abbreviations |
| `data/CompassReading.kt` | `Sources/CompassCore/Models/CompassReading.swift` | Azimuth, sighting bearing, tilt, roll, regime, reliability + `.initial` |
| `data/CompassRegime.kt` | `Sources/CompassCore/Models/CompassRegime.swift` | `.rose`, `.sighting`, `.hint` |
| `data/DisplayRotation.kt` | `Sources/CompassCore/Models/DisplayRotation.swift` | `.rotation0`, `.rotation90`, `.rotation180`, `.rotation270` |
| `data/RotationVector.kt` | `Sources/CompassCore/Models/RotationVector.swift` | `(x, y, z)` quaternion vector part and `toArray()` |
| `data/SensorAccuracy.kt` | `Sources/CompassCore/Models/SensorAccuracy.swift` | 6 accuracy levels, labels, warning flags, signal-bar counts |
| `data/LocationStatus.kt` | `Sources/CompassCore/Models/LocationStatus.swift` | `.present`, `.notPresent`, `.loading`, `.permissionDenied` |
| `data/AppError.kt` | `Sources/CompassCore/Models/AppError.swift` | All 8 upstream enum cases + dialog message formatting |
| `data/AppNightMode.kt` & `data/PreferenceChoice.kt` | `Sources/CompassCore/Models/AppNightMode.swift` | Follow system / Light / Dark with persisted preference strings |
| `ui/theme/Color.kt` & `ui/theme/Theme.kt` | `Sources/CompassApp/Theme/CompassTheme.swift` | Exact Material 3 teal light/dark palette tokens |
| `util/MathUtils.kt` | `Sources/CompassCore/Math/MathUtils.swift` | `rotationMatrixFromVector`, `remapRotationMatrix` for all 4 display rotations, `getClosestNumberFromInterval`, `isAzimuthBetweenTwoPoints`, magnetic declination & expected field strength |
| Android `GeomagneticField` | `Sources/CompassCore/Math/WorldMagneticModel.swift` | Full degree-12 spherical-harmonic WMM implementation matching AOSP `GeomagneticField` |
| `util/CompassReadingCalculator.kt` | `Sources/CompassCore/Math/CompassReadingCalculator.swift` | Exact azimuth/sighting/roll/tilt formulas, reliability threshold `0.30`, full hysteresis state machine (`70°/52°/130°/110°`) and sighting-disabled mode |
| `util/MagneticFieldStrengthFilter.kt` | `Sources/CompassCore/Math/MagneticFieldStrengthFilter.swift` | Exponential low-pass filter (`smoothingFactor = 0.25`) on magnitude |
| `ui/compass/CompassHaptics.kt` | `Sources/CompassCore/Math/CompassHapticTracker.swift` | 2-degree haptic mark hysteresis tracker with silent re-seeding |
| `util/LocationProviderSelector.kt` | `Sources/CompassCore/Math/LocationProviderSelector.swift` | Provider filtering rules preserved and unit-tested |
| `settings/PreferenceConstants.kt` | `Sources/CompassCore/Settings/PreferenceConstants.swift` | Identical preference key strings |
| `settings/SettingsRepository.kt` | `Sources/CompassCore/Settings/SettingsRepository.swift` | All 8 preference getters/setters and publishers |
| `settings/DataStoreSettingsRepository.kt` | `Sources/CompassCore/Settings/UserDefaultsSettingsRepository.swift` | UserDefaults-backed persistence with identical defaults and live Combine publishers |
| `licenses/LicenseRepository.kt` | `Sources/CompassCore/Licenses/LicenseRepository.swift` | License metadata parser, known URL mapping, manual Material Symbols entry, bundled GPL + Apache + BSD + LGPL resources |
| `ui/AppViewModel.kt` | `Sources/CompassCore/ViewModels/AppViewModel.swift` | Theme state + 1-second debounced persistence |
| `ui/compass/CompassViewModel.kt` | `Sources/CompassCore/ViewModels/CompassViewModel.swift` | Reading pipeline, declination application, 1s accuracy debounce, auto-show dialog state machine, permission due tracking, all 6 debounced settings writes |
| `MainActivity.kt` | `Sources/CompassCore/Sensors/CoreMotionCompassSensorProvider.swift` + `Sources/CompassApp/CompassApp.swift` | CoreMotion `CMDeviceMotion`/`CMMagnetometer` + `CLLocationManager` + display rotation mapping + dynamic orientation lock + error reporting |

## 3. UI & Screen Parity (`CompassApp`)

| Upstream Android Screen | iOS SwiftUI Counterpart | Feature Parity |
|---|---|---|
| `ui/MainContent.kt` | `Sources/CompassApp/CompassApp.swift` | Navigation stack: Compass -> Settings -> License / Third-Party Licenses -> License Detail, Light/Dark/System theme switching |
| `ui/compass/CompassScreen.kt` | `Sources/CompassApp/Views/CompassScreenView.swift` | Top bar (title, orientation lock, sensor status, settings), keep screen on (`isIdleTimerDisabled = true`), True North toggle, location section (loading/not present/permission denied/present + Reload location), magnetic field strength readout, sensor dialog + error alert |
| `ui/compass/CompassDisplay.kt` | `Sources/CompassApp/Views/CompassDisplayView.swift` | Crossfade between Rose, Strip, and Hold Level Hint with 250 ms settling window suppressing haptic bursts |
| `ui/compass/CompassRose.kt` | `Sources/CompassApp/Views/CompassRoseView.swift` | Canvas vector rose: fixed heading arrow, 2° ticks, 30° degree labels, N/E/S/W abbreviations, center azimuth + fitted cardinal text |
| `ui/compass/CompassStrip.kt` | `Sources/CompassApp/Views/CompassStripView.swift` | 90°-span horizontal sighting ruler with major ticks, N/E/S/W markers, fixed reticle arrow, large bearing + cardinal readout |
| `ui/compass/SensorStatusDialog.kt` | `Sources/CompassApp/Views/SensorStatusDialogView.swift` | Accuracy icon + label, measured field strength, conditional expected field strength, figure-eight instruction text, vector calibration diagram |
| `ui/settings/SettingsScreen.kt` | `Sources/CompassApp/Views/SettingsScreenView.swift` | Compass section (True North, Haptic feedback, Sighting mode, Sensor accuracy warnings, Magnetic field strength), Display section (Theme), About section (Author, License, Third-party licenses, Source code, Version) |
| `ui/settings/SingleChoiceDialog.kt` | `Sources/CompassApp/Views/SingleChoiceDialogView.swift` | Radio single-choice dialog for Theme |
| `ui/licenses/LicenseScreen.kt` | `Sources/CompassApp/Views/LicenseScreensView.swift` | Scrollable monospaced license viewer |
| `ui/licenses/ThirdPartyLicensesScreen.kt` | `Sources/CompassApp/Views/LicenseScreensView.swift` | Alphabetical third-party library list with detail navigation |

## 4. Preferences Parity

Every upstream preference is ported with identical keys and defaults:

| Preference | Key | Default |
|---|---|---|
| True North | `true_north` | `false` |
| Haptic feedback | `haptic_feedback` | `true` |
| Screen orientation locked | `screen_orientation_locked` | `false` |
| Sighting mode | `sighting_mode` | `true` |
| Sensor accuracy warnings | `auto_show_sensor_status_dialog` | `true` |
| Magnetic field strength | `show_magnetic_field_strength` | `false` |
| Theme | `night_mode` | `follow_system` |
| Location permission requested | `access_location_permission_requested` | `false` |

## 5. Test Suite Parity

All upstream unit tests (`test/`) and instrumented UI tests (`androidTest/`) are ported to XCTest and XCUITest, supplemented with WMM, sensor provider, haptic tracker, and persistence integration tests.

| Upstream Test File | iOS Swift Test Counterpart | Coverage |
|---|---|---|
| `data/AzimuthTest.kt` | `Tests/CompassTests/AzimuthAndNightModeTests.swift` | 16 unit tests covering throw cases, normalization, precision, rounding, all 16 cardinal sectors & junctions, operators, comparable |
| `data/AppNightModeTest.kt` | `Tests/CompassTests/AzimuthAndNightModeTests.swift` | Preference value round-trips, fallback handling, sensor warning flags, error formatting |
| `util/CompassReadingCalculatorTest.kt` | `Tests/CompassTests/CompassReadingCalculatorTests.swift` | 20 unit tests covering bearings, declination, tilt, regime hysteresis, sighting disabled, roll, reliability, invalid matrix |
| `util/MathUtilsTest.kt` & `androidTest/util/MathUtilsInstrumentedTest.kt` | `Tests/CompassTests/MathUtilsAndWMMTests.swift` | Closest interval, azimuth arc, Berlin/Quito/Sydney WMM declination & field strength, rotation vector matrix, display rotation remapping, haptic tracker |
| `util/MagneticFieldStrengthFilterTest.kt` & `util/LocationProviderSelectorTest.kt` | `Tests/CompassTests/MagneticFieldAndLocationProviderTests.swift` | Filter pass-through, steady state, smoothing step, settling; all 7 LocationProviderSelector cases |
| `licenses/LicenseRepositoryTest.kt` | `Tests/CompassTests/LicenseRepositoryTests.swift` | GPL text, sorted combined names, Material Symbols manual resource, BSD URL mapping, unknown URL fallback, empty unknown library, bundled resources |
| `settings/DataStoreSettingsRepositoryTest.kt` | `Tests/CompassTests/SettingsRepositoryTests.swift` | 17 tests covering all defaults, round-trips, and cross-instance persistence |
| `ui/AppViewModelTest.kt` | `Tests/CompassTests/AppViewModelTests.swift` | Initial load, setter, debounce write, no initial write, rapid changes |
| `ui/compass/CompassViewModelTest.kt` | `Tests/CompassTests/CompassViewModelTests.swift` | 42 tests covering initial state, settings loading, rotation updates, accuracy debounce, auto-show dialog state machine, permission request due logic, all debounced writes, declination application |
| `MainActivity.kt` sensor pipeline | `Tests/CompassTests/SensorProviderTests.swift` | Simulated provider launch arguments, explicit events, CoreMotion accuracy & calibration mapping, error propagation, location auth flows |
| `androidTest/InstrumentedTest.kt` | `UITests/CompassUITests/CompassUITests.swift` | 15 XCUITest end-to-end UI flows covering initial state, cardinal/intercardinal compass rose, sighting strip, hold-level hint, sensor status dialog, magnetic field readout toggle, true north shared toggle, settings navigation, theme dialog, GPL license, third-party Material Symbols license, all switches, orientation lock |
