// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - MagneticFieldStrengthFilter.kt

import Foundation

/// Smooths the magnitude of the calibrated magnetometer vector into a steady field-strength reading.
/// Runs an exponential low-pass on the vector magnitude rather than per axis.
public enum MagneticFieldStrengthFilter {
    /// Weight of each new sample in the exponential low-pass (~5 Hz settles within ~1 second).
    public static let smoothingFactor: Float = 0.25

    /// Returns the smoothed field strength in µT after sample `(x, y, z)` in µT.
    /// The first sample (`previous == nil`) passes through unfiltered so the readout does not ramp from zero.
    public static func next(previous: Float?, x: Float, y: Float, z: Float) -> Float {
        let magnitude = sqrt(x * x + y * y + z * z)
        guard let previous else {
            return magnitude
        }
        return previous + smoothingFactor * (magnitude - previous)
    }
}
