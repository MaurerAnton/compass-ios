// SPDX-License-Identifier: GPL-3.0-only
// Sensor abstraction modeled after MainActivity.kt (SensorManager & LocationManager integration).

import Foundation
import Combine

/// Events emitted from platform sensors toward the ViewModel.
public enum SensorEvent: Equatable, Sendable {
    case rotationVector(RotationVector)
    case magneticField(x: Float, y: Float, z: Float)
    case accuracy(SensorAccuracy)
    case error(AppError)
}

/// Permission and location acquisition state emitted from the location provider.
public enum LocationAuthState: Equatable, Sendable {
    case authorized
    case notDetermined
    case denied
}

/// Testable abstraction over real iOS CoreMotion + CoreLocation hardware.
public protocol CompassSensorProviding: AnyObject {
    var eventsPublisher: AnyPublisher<SensorEvent, Never> { get }
    var locationAuthStatePublisher: AnyPublisher<LocationAuthState, Never> { get }
    var locationPublisher: AnyPublisher<GeoLocation, Never> { get }

    func start()
    func stop()
    func requestLocationPermission()
    func requestLocation()
}

/// No-op / inactive implementation used by default previews and tests.
public final class NullCompassSensorProvider: CompassSensorProviding {
    private let eventsSubject = PassthroughSubject<SensorEvent, Never>()
    private let authSubject = CurrentValueSubject<LocationAuthState, Never>(.notDetermined)
    private let locSubject = PassthroughSubject<GeoLocation, Never>()

    public init() {}

    public var eventsPublisher: AnyPublisher<SensorEvent, Never> {
        eventsSubject.eraseToAnyPublisher()
    }

    public var locationAuthStatePublisher: AnyPublisher<LocationAuthState, Never> {
        authSubject.eraseToAnyPublisher()
    }

    public var locationPublisher: AnyPublisher<GeoLocation, Never> {
        locSubject.eraseToAnyPublisher()
    }

    public func start() {}
    public func stop() {}
    public func requestLocationPermission() {}
    public func requestLocation() {}
}
