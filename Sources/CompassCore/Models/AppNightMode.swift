// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - AppNightMode.kt & PreferenceChoice.kt

import Foundation

/// Shared protocol for single-choice preference options persisted as string values.
public protocol PreferenceChoice: CaseIterable, Equatable, Hashable, Sendable where AllCases: RandomAccessCollection {
    var label: String { get }
    var preferenceValue: String { get }
}

/// Theme appearance selection matching upstream `AppNightMode`.
public enum AppNightMode: String, PreferenceChoice, Sendable {
    case followSystem
    case no
    case yes

    public var label: String {
        switch self {
        case .followSystem: return "Follow system"
        case .no: return "Light"
        case .yes: return "Dark"
        }
    }

    public var preferenceValue: String {
        switch self {
        case .followSystem: return "follow_system"
        case .no: return "no"
        case .yes: return "yes"
        }
    }

    /// Maps a persisted preference string back to an `AppNightMode`, falling back to `.followSystem`.
    public static func forPreferenceValue(_ preferenceValue: String) -> AppNightMode {
        switch preferenceValue {
        case "no": return .no
        case "yes": return .yes
        default: return .followSystem
        }
    }
}
