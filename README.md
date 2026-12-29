# Compass for iOS

<!-- SPDX-License-Identifier: GPL-3.0-only -->

A clean, privacy-focused native iOS port of [Kr0oked/Compass](https://github.com/Kr0oked/Compass) built with **Swift**, **SwiftUI**, **CoreMotion**, and **CoreLocation**.

## Features

- **Magnetic & True North**: Switch between magnetic north and true north calculated from your location using the embedded World Magnetic Model (WMM).
- **Adaptive Regime Display**:
  - Flat phone -> rotating vector **Compass Rose** with smooth ticks, degree labels, cardinal markers, and live azimuth / cardinal readout.
  - Upright phone -> **Sighting Compass Strip** designed for aiming at distant landmarks.
  - Face-down phone -> **Hold Level Hint** dimming the frozen rose.
- **Regime Hysteresis**: Asymmetric tilt thresholds (`70°`, `52°`, `130°`, `110°`) prevent visual flicker while tilting the device.
- **Live Magnetic Field Strength**: Optional µT readout on the compass screen with exponential low-pass smoothing and World Magnetic Model expected reference value in the sensor status dialog.
- **Sensor Status & Calibration**: Real-time accuracy indicator, figure-eight calibration instructions and vector diagram, plus one-time auto-show on accuracy drops.
- **Haptic Feedback**: Optional 2-degree tactile ticks while rotating.
- **Screen Orientation Lock & Keep Screen On**: Toggle portrait/landscape lock directly from the top bar and keep the display awake while viewing the compass.
- **Light / Dark / System Themes**: Strictly matches the Material 3 teal palette in both light and dark modes.
- **Third-Party & GPL Licenses**: Built-in license viewer for GNU GPLv3 and all bundled third-party licenses.
- **Zero Trackers, Zero Ads, Minimal Permissions**: Location is requested only when True North is enabled.

## Requirements

- iOS 16.0+
- Xcode 16+ (or XcodeGen to regenerate `Compass.xcodeproj`)
- macOS 15+ for CI builds

## Building & Testing

```bash
xcodegen generate
xcodebuild test \
  -project Compass.xcodeproj \
  -scheme Compass \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Repository Hygiene & LOC Parity

```bash
python3 tools/tidy.py --spdx GPL-3.0-only --upstream-loc 4979 --min-ratio 0.65
```

## Attribution & License

This iOS port is distributed under the **GNU General Public License v3.0 only (`GPL-3.0-only`)**, matching the upstream project. See [LICENSE](LICENSE), [NOTICE](NOTICE), and [PARITY.md](PARITY.md).
