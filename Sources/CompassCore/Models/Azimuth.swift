// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - Azimuth.kt

import Foundation

/// Error thrown when an azimuth is constructed from a non-finite angle.
public enum AzimuthError: Error, Equatable {
    case nonFinite(Float)
}

/// Normalized compass angle in degrees within `[0, 360)`.
///
/// Matches upstream `Azimuth`: normalizes raw degrees with `(angle + 360) % 360`,
/// computes rounded integer degrees and the 16-point cardinal sector.
public struct Azimuth: Equatable, Hashable, Comparable, CustomStringConvertible, Sendable {
    public let degrees: Float
    public let roundedDegrees: Int
    public let cardinalDirection: CardinalDirection

    /// Validates that `rawDegrees` is finite, returning a throwing error otherwise.
    public static func checked(_ rawDegrees: Float) throws -> Azimuth {
        guard rawDegrees.isFinite else {
            throw AzimuthError.nonFinite(rawDegrees)
        }
        return Azimuth(uncheckedDegrees: rawDegrees)
    }

    /// Creates an azimuth from finite degrees in any range.
    /// - Parameter rawDegrees: Angle in degrees. Must be finite.
    public init(_ rawDegrees: Float) {
        precondition(rawDegrees.isFinite, "Degrees must be finite but was '\(rawDegrees)'")
        self.init(uncheckedDegrees: rawDegrees)
    }

    /// Convenience initializer accepting a `Double` angle in degrees.
    public init(degrees rawDegrees: Double) {
        self.init(Float(rawDegrees))
    }

    private init(uncheckedDegrees rawDegrees: Float) {
        let normalized = Azimuth.normalizeAngle(rawDegrees)
        self.degrees = normalized

        let rounded = rawDegrees.rounded(.toNearestOrAwayFromZero)
        let normalizedRounded = Azimuth.normalizeAngle(rounded)
        self.roundedDegrees = Int(normalizedRounded)

        self.cardinalDirection = Azimuth.cardinalDirection(for: normalized)
    }

    /// Normalizes an angle in degrees into the `[0, 360)` range using float32 arithmetic
    /// to match upstream Kotlin `Float` semantics.
    public static func normalizeAngle(_ angleInDegrees: Float) -> Float {
        let shifted = angleInDegrees + Float(360.0)
        var result = shifted.truncatingRemainder(dividingBy: Float(360.0))
        if result < 0 {
            result += Float(360.0)
        }
        // Guard against floating-point edge cases where subnormal + 360 rounds to 360 and
        // max float produces an exact multiple of 360.
        if result >= Float(360.0) {
            result.formTruncatingRemainder(dividingBy: Float(360.0))
        }
        return result
    }

    /// Maps normalized degrees `[0, 360)` to one of the 16 sectors of 22.5° each.
    public static func cardinalDirection(for normalizedDegrees: Float) -> CardinalDirection {
        switch normalizedDegrees {
        case 11.25..<33.75: return .northNortheast
        case 33.75..<56.25: return .northeast
        case 56.25..<78.75: return .eastNortheast
        case 78.75..<101.25: return .east
        case 101.25..<123.75: return .eastSoutheast
        case 123.75..<146.25: return .southeast
        case 146.25..<168.75: return .southSoutheast
        case 168.75..<191.25: return .south
        case 191.25..<213.75: return .southSouthwest
        case 213.75..<236.25: return .southwest
        case 236.25..<258.75: return .westSouthwest
        case 258.75..<281.25: return .west
        case 281.25..<303.75: return .westNorthwest
        case 303.75..<326.25: return .northwest
        case 326.25..<348.75: return .northNorthwest
        default: return .north
        }
    }

    public var description: String {
        "Azimuth(degrees=\(degrees))"
    }

    public static func + (lhs: Azimuth, rhs: Float) -> Azimuth {
        Azimuth(lhs.degrees + rhs)
    }

    public static func - (lhs: Azimuth, rhs: Float) -> Azimuth {
        Azimuth(lhs.degrees - rhs)
    }

    public static func < (lhs: Azimuth, rhs: Azimuth) -> Bool {
        lhs.degrees < rhs.degrees
    }

    public static func <= (lhs: Azimuth, rhs: Azimuth) -> Bool {
        lhs.degrees <= rhs.degrees
    }

    public static func > (lhs: Azimuth, rhs: Azimuth) -> Bool {
        lhs.degrees > rhs.degrees
    }

    public static func >= (lhs: Azimuth, rhs: Azimuth) -> Bool {
        lhs.degrees >= rhs.degrees
    }

    /// Shortest signed angular delta from `from` to `to` in `(-180, 180]`.
    public static func shortestDelta(from: Azimuth, to: Azimuth) -> Float {
        var delta = (to.degrees - from.degrees).truncatingRemainder(dividingBy: 360.0)
        if delta > 180.0 { delta -= 360.0 }
        if delta < -180.0 { delta += 360.0 }
        return delta
    }
}
