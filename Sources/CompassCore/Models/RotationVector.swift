// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - RotationVector.kt

import Foundation

/// Rotation vector `(x, y, z)` representing device orientation as a unit quaternion's vector part.
public struct RotationVector: Equatable, Hashable, Sendable {
    public let x: Float
    public let y: Float
    public let z: Float

    public init(x: Float, y: Float, z: Float) {
        self.x = x
        self.y = y
        self.z = z
    }

    public func toArray() -> [Float] {
        [x, y, z]
    }
}
