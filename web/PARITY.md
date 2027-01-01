<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Compass Web PWA Parity Matrix

- Upstream Android repo: `Kr0oked/Compass` (`GPL-3.0-only`, commit `70596a8`)
- iOS Swift reference port: `Sources/CompassCore/` + `Sources/CompassApp/` (4,708 source LOC)
- Web PWA implementation: `web/src/core/` + `web/src/ui/`

| Swift / Android Module | Web TypeScript Module | Status |
|---|---|---|
| `WorldMagneticModel.swift` | `web/src/core/wmm.ts` | Complete: verbatim WMM-2020 Gauss coefficients (degrees 1–12), secular variation, Schmidt quasi-normalization, exact AOSP GeomagneticField recurrence |
| `Azimuth.swift`, `CardinalDirection.swift`, `MathUtils.swift`, `MagneticFieldStrengthFilter.swift`, `CompassHapticTracker.swift` | `web/src/core/mathUtils.ts` | Complete: 16-sector cardinal directions, float32 normalization, Shepperd quaternion -> matrix, `remapCoordinateSystem` for 0/90/180/270, 0.25 exponential field filter, 2-degree haptic tracker |
| `CompassReadingCalculator.swift` | `web/src/core/compassCalculator.ts` | Complete: exact asymmetric hysteresis (`70° / 52° / 130° / 110°`), sighting-mode toggle, reliability threshold `0.30` |
| `SettingsRepository.swift`, `CompassViewModel.swift` | `web/src/core/compassSettings.ts` | Complete: all 7 preference keys, accuracy auto-show dialog tracking, location/declination updates, haptic trigger |
| `CoreMotionCompassSensorProvider.swift`, `LocationProviderSelector.swift` | `web/src/core/compassSensorBridge.ts` | Complete: W3C `DeviceOrientationEvent` quaternion bridge + `Geolocation` + live simulation fallback for desktop/testing |
| `CompassRoseView`, `CompassStripView`, `CompassDisplayView`, `CompassScreenView`, `SensorStatusDialogView`, `SettingsScreenView`, `LicenseScreensView` | `web/src/core/compassGeometry.ts` + `web/src/ui/app.ts` + `web/src/styles.css` | Complete: Canvas rotating rose (ticks, rotated degree/cardinal labels, needle), sighting strip, hold-level hint, figure-eight calibration diagram, Material 3 teal light/dark themes, settings & license viewer |
| `CompassAnalytics / Geodetic Math` | `web/src/core/compassAnalytics.ts` | Complete: WGS84 geodetic/ECEF conversions, haversine distance, initial bearing, circular heading smoother, solar position helper |
| PWA App Shell | `web/manifest.webmanifest` + `web/public/sw.js` + icons | Complete: installable standalone offline PWA |
