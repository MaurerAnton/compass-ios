// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassRegime.kt

import Foundation

/// Which compass visualization is appropriate for the current device orientation.
///
/// Selected from the screen-normal tilt with hysteresis; see `CompassReadingCalculator`.
public enum CompassRegime: String, Equatable, Hashable, CaseIterable, Sendable {
    /// Screen roughly horizontal: the rotating compass rose.
    case rose

    /// Screen roughly vertical: the sighting strip showing where the phone's back points.
    case sighting

    /// Screen roughly face-down: a "hold level" hint; the rose is not meaningful here.
    case hint
}
