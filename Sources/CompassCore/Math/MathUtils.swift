// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - MathUtils.kt

import Foundation

/// Mathematically equivalent port of upstream `MathUtils.kt` detached from Android SDK classes.
public enum MathUtils {
    private static let rotationMatrixSize = 9
    private static let nanoTeslaPerMicroTesla: Float = 1000.0

    /// Device-to-world rotation matrix for the rotation vector, remapped so that its axes
    /// follow the current display rotation. The result feeds `CompassReadingCalculator`.
    public static func remappedRotationMatrix(
        rotationVector: RotationVector,
        displayRotation: DisplayRotation
    ) -> [Float] {
        let matrix = rotationMatrixFromVector(rotationVector)
        return remapRotationMatrix(matrix, displayRotation: displayRotation)
    }

    /// Converts a 3-element rotation vector `(x, y, z)` into a 9-element row-major
    /// rotation matrix using the exact formula of `android.hardware.SensorManager.getRotationMatrixFromVector`.
    public static func rotationMatrixFromVector(_ rotationVector: RotationVector) -> [Float] {
        let q1 = rotationVector.x
        let q2 = rotationVector.y
        let q3 = rotationVector.z
        let q0Sq = max(0.0, 1.0 - q1 * q1 - q2 * q2 - q3 * q3)
        let q0 = sqrt(q0Sq)
        let sqQ1 = 2.0 * q1 * q1
        let sqQ2 = 2.0 * q2 * q2
        let sqQ3 = 2.0 * q3 * q3
        let q1q2 = 2.0 * q1 * q2
        let q3q0 = 2.0 * q3 * q0
        let q1q3 = 2.0 * q1 * q3
        let q2q0 = 2.0 * q2 * q0
        let q2q3 = 2.0 * q2 * q3
        let q1q0 = 2.0 * q1 * q0

        var r = [Float](repeating: 0.0, count: rotationMatrixSize)
        r[0] = 1.0 - sqQ2 - sqQ3
        r[1] = q1q2 - q3q0
        r[2] = q1q3 + q2q0
        r[3] = q1q2 + q3q0
        r[4] = 1.0 - sqQ1 - sqQ3
        r[5] = q2q3 - q1q0
        r[6] = q1q3 - q2q0
        r[7] = q2q3 + q1q0
        r[8] = 1.0 - sqQ1 - sqQ2
        return r
    }

    /// Remaps a 9-element device-to-world matrix according to the display rotation,
    /// matching `SensorManager.remapCoordinateSystem`.
    public static func remapRotationMatrix(
        _ rotationMatrix: [Float],
        displayRotation: DisplayRotation
    ) -> [Float] {
        switch displayRotation {
        case .rotation0:
            return remapRotationMatrix(rotationMatrix, newX: 1, newY: 2)
        case .rotation90:
            return remapRotationMatrix(rotationMatrix, newX: 2, newY: -1)
        case .rotation180:
            return remapRotationMatrix(rotationMatrix, newX: -1, newY: -2)
        case .rotation270:
            return remapRotationMatrix(rotationMatrix, newX: -2, newY: 1)
        }
    }

    /// Axis constants match `SensorManager.AXIS_X = 1`, `AXIS_Y = 2`, `AXIS_Z = 3`
    /// and their negations `AXIS_MINUS_X = -1`, `AXIS_MINUS_Y = -2`, `AXIS_MINUS_Z = -3`.
    private static func remapRotationMatrix(
        _ matrix: [Float],
        newX: Int,
        newY: Int
    ) -> [Float] {
        var out = [Float](repeating: 0.0, count: rotationMatrixSize)
        let xCol = abs(newX) - 1
        let xSign: Float = newX < 0 ? -1.0 : 1.0
        let yCol = abs(newY) - 1
        let ySign: Float = newY < 0 ? -1.0 : 1.0
        let zCol = 3 - xCol - yCol
        let zSign: Float = 1.0

        // remapCoordinateSystem computes outR = M * inR where M's rows define new axes in old frame.
        for col in 0..<3 {
            out[0 * 3 + col] = matrix[xCol * 3 + col] * xSign
            out[1 * 3 + col] = matrix[yCol * 3 + col] * ySign
            out[2 * 3 + col] = matrix[zCol * 3 + col] * zSign
        }
        return out
    }

    /// Magnetic declination in degrees at `location` (east positive), computed via WMM.
    public static func getMagneticDeclination(location: GeoLocation) -> Float {
        WorldMagneticModel.declination(for: location)
    }

    /// Total geomagnetic field strength in µT predicted by the model at `location`.
    public static func getExpectedMagneticFieldStrength(location: GeoLocation) -> Float {
        WorldMagneticModel.totalFieldMicrotesla(for: location)
    }

    /// Rounds `number` to the closest multiple of `interval` (half away from zero).
    public static func getClosestNumberFromInterval(number: Float, interval: Float) -> Float {
        guard interval != 0 else { return 0 }
        return (number / interval).rounded(.toNearestOrAwayFromZero) * interval
    }

    /// Checks whether `azimuth` lies on the shorter clockwise arc between `pointA` and `pointB`.
    /// Direct port of upstream `isAzimuthBetweenTwoPoints` used for circular haptic mark detection.
    public static func isAzimuthBetweenTwoPoints(
        azimuth: Azimuth,
        pointA: Azimuth,
        pointB: Azimuth
    ) -> Bool {
        let aToB = (pointB.degrees - pointA.degrees + 360.0).truncatingRemainder(dividingBy: 360.0)
        let aToAzimuth = (azimuth.degrees - pointA.degrees + 360.0).truncatingRemainder(dividingBy: 360.0)
        return (aToB <= 180.0) != (aToAzimuth > aToB)
    }

    /// Returns the signed angular difference from `bearing` to the nearest `interval`-degree mark.
    public static func signedDelta(_ rawDegrees: Float) -> Float {
        var delta = rawDegrees.truncatingRemainder(dividingBy: 360.0)
        if delta > 180.0 { delta -= 360.0 }
        if delta < -180.0 { delta += 360.0 }
        return delta
    }

    /// Formats a magnetic field strength in microteslas as `"<rounded>\u{00A0}µT"`.
    public static func formatMagneticFieldStrength(_ microtesla: Float) -> String {
        let rounded = Int(microtesla.rounded(.toNearestOrAwayFromZero))
        return "\(rounded)\u{00A0}µT"
    }
}
