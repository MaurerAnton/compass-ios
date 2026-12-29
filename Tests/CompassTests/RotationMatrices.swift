// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - RotationMatrices.kt

import Foundation

/// Builds a 9-element device-to-world rotation matrix (world = East-North-Up) that
/// `CompassReadingCalculator` reads back as the given yaw, pitch, and roll angles.
///
/// Reference poses (all angles 0 unless noted):
/// - identity: phone flat, screen up, top edge pointing north
/// - `yaw = 90`: top edge rotated to point east
/// - `pitch = 90`: phone upright, screen facing north, back facing south (tilt 90)
/// - `pitch = 180`: phone flat, face down (tilt 180)
func makeRotationMatrix(
    yawDegrees: Float = 0,
    pitchDegrees: Float = 0,
    rollDegrees: Float = 0
) -> [Float] {
    let rz = rotationAboutZ(Double(yawDegrees) * .pi / 180.0)
    let rx = rotationAboutX(Double(pitchDegrees) * .pi / 180.0)
    let ry = rotationAboutY(Double(rollDegrees) * .pi / 180.0)
    return multiply9(multiply9(rz, rx), ry)
}

func flatRotationMatrix(atAzimuthDegrees azimuthDegrees: Float) -> [Float] {
    let radians = Double(azimuthDegrees) * .pi / 180.0
    let s = Float(sin(radians))
    let c = Float(cos(radians))
    return [c, s, 0, -s, c, 0, 0, 0, 1]
}

private func rotationAboutZ(_ a: Double) -> [Float] {
    [
        Float(cos(a)), Float(sin(a)), 0,
        Float(-sin(a)), Float(cos(a)), 0,
        0, 0, 1,
    ]
}

private func rotationAboutX(_ p: Double) -> [Float] {
    [
        1, 0, 0,
        0, Float(cos(p)), Float(sin(p)),
        0, Float(-sin(p)), Float(cos(p)),
    ]
}

private func rotationAboutY(_ r: Double) -> [Float] {
    [
        Float(cos(r)), 0, Float(sin(r)),
        0, 1, 0,
        Float(-sin(r)), 0, Float(cos(r)),
    ]
}

private func multiply9(_ a: [Float], _ b: [Float]) -> [Float] {
    var result = [Float](repeating: 0, count: 9)
    for row in 0..<3 {
        for col in 0..<3 {
            var sum: Float = 0
            for k in 0..<3 {
                sum += a[row * 3 + k] * b[k * 3 + col]
            }
            result[row * 3 + col] = sum
        }
    }
    return result
}
