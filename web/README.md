<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Compass Web PWA

Installable offline Progressive Web App (PWA) port of **Compass** (`Kr0oked/Compass`, `GPL-3.0-only`).

## Features

- Full WMM-2020 spherical harmonic geomagnetic model for True North declination & expected local field strength
- Adaptive regimes with asymmetric hysteresis (`70° / 52° / 130° / 110°`): Flat Compass Rose, Upright Sighting Strip, Face-down Hold Level Hint
- Interactive heading & tilt simulation bar so desktop/all browsers work offline without a magnetometer, plus real `DeviceOrientationEvent` + `Geolocation` integration
- 16-point cardinal directions, 2-degree haptic feedback, exponential magnetic field strength filter, and figure-eight calibration diagram
- Material 3 teal Light / Dark / System themes, full settings persistence, GNU GPLv3 & third-party license browser, installable offline PWA Service Worker

## Development & Verification

```bash
cd web
npm ci
npm run typecheck
npm run test -- --run --coverage
npm run build
npm run test:e2e
```

```bash
python3 tools/web_tidy.py --spdx GPL-3.0-only --max-swift-loc 4708 --min-ratio 0.55
```
