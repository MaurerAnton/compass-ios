// SPDX-License-Identifier: GPL-3.0-only
// Supports Location data model on iOS without requiring Android Location class.

import Foundation
import CoreLocation
import Combine

/// Platform-independent geographic fix used for declination and expected magnetic field computations.
public struct GeoLocation: Equatable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let altitude: Double
    public let timestampMilliseconds: Int64

    public init(
        latitude: Double,
        longitude: Double,
        altitude: Double = 0.0,
        timestampMilliseconds: Int64 = Int64(Date().timeIntervalSince1970 * 1000.0)
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.timestampMilliseconds = timestampMilliseconds
    }

    public init(coordinate: CLLocationCoordinate2D, altitude: Double = 0.0, date: Date = Date()) {
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
        self.altitude = altitude
        self.timestampMilliseconds = Int64(date.timeIntervalSince1970 * 1000.0)
    }

    public init(coreLocation: CLLocation) {
        self.latitude = coreLocation.coordinate.latitude
        self.longitude = coreLocation.coordinate.longitude
        self.altitude = coreLocation.altitude
        self.timestampMilliseconds = Int64(coreLocation.timestamp.timeIntervalSince1970 * 1000.0)
    }

    /// Julian day number derived from timestamp (or current date).
    public var timeIntervalSince1970: TimeInterval {
        TimeInterval(timestampMilliseconds) / 1000.0
    }

    public var date: Date {
        Date(timeIntervalSince1970: timeIntervalSince1970)
    }
}
