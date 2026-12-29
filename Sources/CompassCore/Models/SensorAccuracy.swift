// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - SensorAccuracy.kt

import Foundation

/// Reported accuracy of the magnetometer / heading sensor.
public enum SensorAccuracy: String, CaseIterable, Equatable, Hashable, Sendable {
    case unknown
    case noContact
    case unreliable
    case low
    case medium
    case high

    public var label: String {
        switch self {
        case .unknown: return "Unknown"
        case .noContact: return "No contact"
        case .unreliable: return "Unreliable"
        case .low: return "Low accuracy"
        case .medium: return "Medium accuracy"
        case .high: return "High accuracy"
        }
    }

    /// SF Symbol name corresponding to the upstream cellular signal bar icons.
    public var systemImageName: String {
        switch self {
        case .unknown: return "antenna.radiowaves.left.and.right.slash"
        case .noContact: return "wifi.slash"
        case .unreliable: return "cellularbars"
        case .low: return "cellularbars"
        case .medium: return "cellularbars"
        case .high: return "cellularbars"
        }
    }

    /// Number of lit signal bars (0...4) for visual rendering in custom signal icon.
    public var barsCount: Int {
        switch self {
        case .unknown, .noContact, .unreliable: return 0
        case .low: return 1
        case .medium: return 2
        case .high: return 4
        }
    }

    /// Whether this accuracy level represents a warning that the user should be notified about.
    public var isWarning: Bool {
        switch self {
        case .unknown, .high: return false
        case .noContact, .unreliable, .low, .medium: return true
        }
    }
}
