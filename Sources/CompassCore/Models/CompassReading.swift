// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassReading.kt

import Foundation

/// The complete compass state derived from a single device orientation.
///
/// Both bearings are always populated (the crossfade between regimes needs both);
/// declination is already applied to them when true north is active.
public struct CompassReading: Equatable, Hashable, Sendable {
    /// Heading of the phone's top edge projected onto the horizontal plane, for the rose.
    public let azimuth: Azimuth
    /// Heading of the phone's back projected onto the horizontal plane, for the sighting strip.
    public let sightingBearing: Azimuth
    /// Angle of the screen normal away from straight up, in degrees (0 flat face-up, 90 upright, 180 face-down).
    public let tilt: Float
    /// Rotation about the screen normal, in degrees.
    public let roll: Float
    /// Which visualization is appropriate for this orientation.
    public let regime: CompassRegime
    /// Whether the active regime's bearing is currently trustworthy (gates haptic feedback).
    public let reliable: Bool

    public init(
        azimuth: Azimuth,
        sightingBearing: Azimuth,
        tilt: Float,
        roll: Float,
        regime: CompassRegime,
        reliable: Bool
    ) {
        self.azimuth = azimuth
        self.sightingBearing = sightingBearing
        self.tilt = tilt
        self.roll = roll
        self.regime = regime
        self.reliable = reliable
    }

    public static let initial = CompassReading(
        azimuth: Azimuth(0.0),
        sightingBearing: Azimuth(0.0),
        tilt: 0.0,
        roll: 0.0,
        regime: .rose,
        reliable: false
    )
}
