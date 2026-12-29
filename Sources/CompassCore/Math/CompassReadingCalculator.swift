// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassReadingCalculator.kt

import Foundation

/// Pure error thrown when an invalid rotation matrix size is passed.
public enum CompassCalculatorError: Error, Equatable {
    case invalidMatrixSize(Int)
}

/// Turns a remapped device-to-world rotation matrix into a `CompassReading`.
///
/// The world frame is East-North-Up. A 9-element row-major matrix `r` maps a device vector
/// to world coordinates, so its columns are the device axes expressed in world coordinates:
/// - column 1 (`r[1]`, `r[4]`, `r[7]`) is the device +Y axis (top edge of the phone)
/// - column 2 (`r[2]`, `r[5]`, `r[8]`) is the device +Z axis (screen normal)
public enum CompassReadingCalculator {
    /// Screen-normal tilt above which the rose gives way to the sighting strip.
    public static let roseToSightingEnterDegrees: Float = 70.0

    /// Screen-normal tilt below which the sighting strip gives way back to the rose.
    public static let sightingToRoseExitDegrees: Float = 52.0

    /// Screen-normal tilt above which the sighting strip gives way to the hold-level hint.
    public static let sightingToHintEnterDegrees: Float = 130.0

    /// Screen-normal tilt below which the hint gives way back to the sighting strip.
    public static let hintToSightingExitDegrees: Float = 110.0

    /// Minimum horizontal component of the active regime's reference axis for reliability.
    private static let reliableMinHorizontalComponent: Float = 0.30

    /// Computes the next `CompassReading` from the previous reading (for hysteresis) and the
    /// remapped rotation matrix.
    public static func next(
        previous: CompassReading,
        r: [Float],
        declinationDegrees: Float,
        sightingModeEnabled: Bool = true
    ) throws -> CompassReading {
        guard r.count == 9 else {
            throw CompassCalculatorError.invalidMatrixSize(r.count)
        }

        let azimuthDegrees = toDegrees(atan2(r[1], r[4]))
        let sightingBearingDegrees = toDegrees(atan2(-r[2], -r[5]))
        let rollDegrees = toDegrees(atan2(-r[6], r[8]))
        let clampedR8 = max(-1.0, min(1.0, r[8]))
        let tiltDegrees = toDegrees(acos(clampedR8))

        let regime = nextRegime(
            previous: previous.regime,
            tilt: tiltDegrees,
            sightingModeEnabled: sightingModeEnabled
        )

        let horizontalComponent: Float
        switch regime {
        case .rose:
            horizontalComponent = hypot(r[1], r[4])
        case .sighting:
            horizontalComponent = hypot(r[2], r[5])
        case .hint:
            horizontalComponent = 0.0
        }
        let reliable = regime != .hint && horizontalComponent >= reliableMinHorizontalComponent

        return CompassReading(
            azimuth: Azimuth(azimuthDegrees + declinationDegrees),
            sightingBearing: Azimuth(sightingBearingDegrees + declinationDegrees),
            tilt: tiltDegrees,
            roll: rollDegrees,
            regime: regime,
            reliable: reliable
        )
    }

    /// Regime is chosen from the current tilt with per-boundary hysteresis.
    /// Non-adjacent jumps (ROSE <-> HINT) are allowed so fast flips are not stuck in SIGHTING.
    public static func nextRegime(
        previous: CompassRegime,
        tilt: Float,
        sightingModeEnabled: Bool
    ) -> CompassRegime {
        if !sightingModeEnabled {
            return nextRegimeWithoutSighting(previous: previous, tilt: tilt)
        }

        switch previous {
        case .rose:
            if tilt > sightingToHintEnterDegrees {
                return .hint
            } else if tilt > roseToSightingEnterDegrees {
                return .sighting
            } else {
                return .rose
            }
        case .sighting:
            if tilt > sightingToHintEnterDegrees {
                return .hint
            } else if tilt < sightingToRoseExitDegrees {
                return .rose
            } else {
                return .sighting
            }
        case .hint:
            if tilt < sightingToRoseExitDegrees {
                return .rose
            } else if tilt < hintToSightingExitDegrees {
                return .sighting
            } else {
                return .hint
            }
        }
    }

    /// With sighting mode disabled, SIGHTING is unreachable: ROSE extends up to 130°,
    /// where HINT takes over. HINT exits back to ROSE below 52°.
    private static func nextRegimeWithoutSighting(
        previous: CompassRegime,
        tilt: Float
    ) -> CompassRegime {
        switch previous {
        case .hint:
            return tilt < sightingToRoseExitDegrees ? .rose : .hint
        case .rose, .sighting:
            return tilt > sightingToHintEnterDegrees ? .hint : .rose
        }
    }

    private static func toDegrees(_ radians: Float) -> Float {
        Float(Double(radians) * 180.0 / .pi)
    }
}
