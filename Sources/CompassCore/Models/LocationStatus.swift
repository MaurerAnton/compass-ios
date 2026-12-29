// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - LocationStatus.kt

import Foundation

/// Current state of location acquisition used for true north declination and expected field strength.
public enum LocationStatus: String, Equatable, Hashable, CaseIterable, Sendable {
    case present
    case notPresent
    case loading
    case permissionDenied
}
