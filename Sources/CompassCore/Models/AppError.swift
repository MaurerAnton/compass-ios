// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - AppError.kt

import Foundation

/// Fatal or recoverable platform errors surfaced to the user via an error dialog.
public enum AppError: String, Equatable, Hashable, CaseIterable, Sendable {
    case sensorManagerNotPresent = "SENSOR_MANAGER_NOT_PRESENT"
    case rotationVectorSensorNotAvailable = "ROTATION_VECTOR_SENSOR_NOT_AVAILABLE"
    case rotationVectorSensorFailed = "ROTATION_VECTOR_SENSOR_FAILED"
    case magneticFieldSensorNotAvailable = "MAGNETIC_FIELD_SENSOR_NOT_AVAILABLE"
    case magneticFieldSensorFailed = "MAGNETIC_FIELD_SENSOR_FAILED"
    case locationManagerNotPresent = "LOCATION_MANAGER_NOT_PRESENT"
    case locationDisabled = "LOCATION_DISABLED"
    case noLocationProviderAvailable = "NO_LOCATION_PROVIDER_AVAILABLE"

    /// Human-readable summary message corresponding to the upstream string resource.
    public var message: String {
        switch self {
        case .sensorManagerNotPresent,
             .rotationVectorSensorNotAvailable,
             .rotationVectorSensorFailed,
             .magneticFieldSensorNotAvailable,
             .magneticFieldSensorFailed:
            return "Sensor not available"
        case .locationManagerNotPresent,
             .locationDisabled,
             .noLocationProviderAvailable:
            return "Location not available"
        }
    }

    /// Full dialog message formatting `Message: <summary>\nDetails: <rawValue>`.
    public var formattedDialogMessage: String {
        "An error occurred.\nMessage: \(message)\nDetails: \(rawValue)"
    }
}
