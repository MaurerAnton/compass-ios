// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - DisplayRotation.kt

import Foundation

/// Device display orientation relative to its natural portrait orientation.
public enum DisplayRotation: Int, Equatable, Hashable, CaseIterable, Sendable {
    case rotation0 = 0
    case rotation90 = 90
    case rotation180 = 180
    case rotation270 = 270
}
