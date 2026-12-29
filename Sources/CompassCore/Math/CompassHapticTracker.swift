// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassHaptics.kt

import Foundation

/// Pure stateful hysteresis tracker for compass haptic ticks every 2 degrees.
///
/// Fires whenever the bearing crosses out of the ±2° window around the most recently
/// haptic-acknowledged mark. Clearing resets the reference point silently so re-enabling
/// haptics never fires a burst.
public struct CompassHapticTracker: Sendable {
    public static let feedbackIntervalDegrees: Float = 2.0

    private var lastFeedbackPoint: Azimuth?
    private var enabled: Bool = false

    public init() {}

    /// Updates the tracker with the latest enabled state and bearing.
    /// - Returns: `true` if the caller should perform a haptic tick.
    public mutating func update(enabled: Bool, bearing: Azimuth) -> Bool {
        guard enabled else {
            self.enabled = false
            self.lastFeedbackPoint = nil
            return false
        }

        let lastWasEnabled = self.enabled
        self.enabled = true

        guard lastWasEnabled, let lastPoint = lastFeedbackPoint else {
            // Seed silently on first enable or recovery without firing a burst.
            self.lastFeedbackPoint = Self.closestMark(for: bearing)
            return false
        }

        let insideCurrentMark = MathUtils.isAzimuthBetweenTwoPoints(
            azimuth: bearing,
            pointA: lastPoint - Self.feedbackIntervalDegrees,
            pointB: lastPoint + Self.feedbackIntervalDegrees
        )
        if !insideCurrentMark {
            self.lastFeedbackPoint = Self.closestMark(for: bearing)
            return true
        }
        return false
    }

    /// Resets internal state.
    public mutating func reset() {
        enabled = false
        lastFeedbackPoint = nil
    }

    /// Returns the nearest 2° mark for `bearing`.
    public static func closestMark(for bearing: Azimuth) -> Azimuth {
        Azimuth(MathUtils.getClosestNumberFromInterval(
            number: bearing.degrees,
            interval: feedbackIntervalDegrees
        ))
    }
}
