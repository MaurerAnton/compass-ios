// SPDX-License-Identifier: GPL-3.0-only
// Real iOS sensor provider using CoreMotion (CMDeviceMotion + CMMagnetometer) and CoreLocation (CLHeading).

import Foundation
import Combine
import CoreMotion
import CoreLocation
import UIKit

/// Production iOS sensor provider bridging CoreMotion `CMDeviceMotion` attitude and
/// `CMMagnetometer` readings into the same rotation-matrix / magnetic-field stream consumed
/// by `CompassViewModel`.
public final class CoreMotionCompassSensorProvider: NSObject, CompassSensorProviding, CLLocationManagerDelegate {
    private let motionManager = CMMotionManager()
    private let locationManager = CLLocationManager()

    private let eventsSubject = PassthroughSubject<SensorEvent, Never>()
    private let authSubject = CurrentValueSubject<LocationAuthState, Never>(.notDetermined)

    private let headingLock = NSLock()
    private var latestMagneticHeadingDegrees: Double?
    private var latestTrueHeadingDegrees: Double?
    private var latestHeadingAccuracyDegrees: Double = -1.0
    private var usingArbitraryFrame = false
    private var isRunning = false
    private var isLocationRequested = false

    public override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.headingFilter = 1.0
    }

    public var eventsPublisher: AnyPublisher<SensorEvent, Never> {
        eventsSubject.eraseToAnyPublisher()
    }

    public var locationAuthStatePublisher: AnyPublisher<LocationAuthState, Never> {
        authSubject.eraseToAnyPublisher()
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true

        if motionManager.isDeviceMotionAvailable {
            let availableFrames = CMMotionManager.availableAttitudeReferenceFrames()
            if availableFrames.contains(.xMagneticNorthZVertical) {
                usingArbitraryFrame = false
                motionManager.startDeviceMotionUpdates(
                    using: .xMagneticNorthZVertical,
                    to: .main
                ) { [weak self] motion, error in
                    self?.handleDeviceMotion(motion, error: error)
                }
            } else {
                usingArbitraryFrame = true
                motionManager.startDeviceMotionUpdates(
                    using: .xArbitraryZVertical,
                    to: .main
                ) { [weak self] motion, error in
                    self?.handleDeviceMotion(motion, error: error)
                }
            }
        } else {
            eventsSubject.send(.error(.rotationVectorSensorNotAvailable))
            if motionManager.isMagnetometerAvailable {
                motionManager.startMagnetometerUpdates(to: .main) { [weak self] data, error in
                    guard let self else { return }
                    if error != nil {
                        self.eventsSubject.send(.error(.magneticFieldSensorFailed))
                        return
                    }
                    guard let magneticField = data?.magneticField else { return }
                    self.eventsSubject.send(.magneticField(
                        x: Float(magneticField.x),
                        y: Float(magneticField.y),
                        z: Float(magneticField.z)
                    ))
                }
            } else {
                eventsSubject.send(.error(.magneticFieldSensorNotAvailable))
            }
        }

        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }

    public func stop() {
        guard isRunning else { return }
        isRunning = false
        motionManager.stopDeviceMotionUpdates()
        motionManager.stopMagnetometerUpdates()
        locationManager.stopUpdatingHeading()
        locationManager.stopUpdatingLocation()
        isLocationRequested = false
    }

    public func requestLocationPermission() {
        switch locationManager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            authSubject.send(.authorized)
        case .denied, .restricted:
            authSubject.send(.denied)
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        @unknown default:
            authSubject.send(.denied)
        }
    }

    public func requestLocation() {
        switch locationManager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            break
        case .denied, .restricted:
            authSubject.send(.denied)
            return
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
            return
        @unknown default:
            authSubject.send(.denied)
            return
        }

        isLocationRequested = true
        if let lastLocation = locationManager.location {
            publishLocation(lastLocation)
        }
        locationManager.requestLocation()
    }

    // MARK: - CMDeviceMotion -> Raw device-to-world rotation matrix (Android ENU convention)

    private func handleDeviceMotion(_ motion: CMDeviceMotion?, error: Error?) {
        if let error {
            _ = error
            eventsSubject.send(.error(.rotationVectorSensorFailed))
            return
        }
        guard let motion else { return }

        let matrix = motion.attitude.rotationMatrix
        // iOS CMRotationMatrix (m11..m33) maps a device vector to reference frame:
        // Reference frame for .xMagneticNorthZVertical is (X = Magnetic North, Y = West, Z = Up).
        // Android SensorManager ENU frame is (X = East, Y = North, Z = Up).
        // World transformation T maps iOS World (N, W, U) -> Android ENU (E, N, U):
        //   E = -W = -y_ios
        //   N =  X =  x_ios
        //   U =  Z =  z_ios
        // So T rows: [0, -1, 0; 1, 0, 0; 0, 0, 1].
        let rIos: [Double] = [
            matrix.m11, matrix.m12, matrix.m13,
            matrix.m21, matrix.m22, matrix.m23,
            matrix.m31, matrix.m32, matrix.m33,
        ]

        var rAndroid: [Float] = [Float](repeating: 0.0, count: 9)
        // Row 0 of T * R = -Row 1 of R
        // Row 1 of T * R = +Row 0 of R
        // Row 2 of T * R = +Row 2 of R
        rAndroid[0] = Float(-rIos[3])
        rAndroid[1] = Float(-rIos[4])
        rAndroid[2] = Float(-rIos[5])
        rAndroid[3] = Float(rIos[0])
        rAndroid[4] = Float(rIos[1])
        rAndroid[5] = Float(rIos[2])
        rAndroid[6] = Float(rIos[6])
        rAndroid[7] = Float(rIos[7])
        rAndroid[8] = Float(rIos[8])

        // If fallback arbitrary frame was used, rotate world Yaw by measured magnetic heading.
        var finalMatrix = rAndroid
        if usingArbitraryFrame {
            headingLock.lock()
            let heading = latestMagneticHeadingDegrees
            headingLock.unlock()
            if let heading {
                let yawRad = heading * .pi / 180.0
                let c = Float(cos(yawRad))
                let s = Float(sin(yawRad))
                let rz: [Float] = [
                    c, s, 0,
                    -s, c, 0,
                    1.0, 1.0, 1.0,
                ]
                _ = rz
                finalMatrix = rotateMatrixAroundZ(rAndroid, radians: Float(yawRad))
            }
        }

        let displayRotation = currentDisplayRotation()
        let remapped = MathUtils.remapRotationMatrix(finalMatrix, displayRotation: displayRotation)

        // Convert rotation matrix back to rotation vector (x, y, z) for the unified stream.
        let rotationVector = rotationVectorFromMatrix(remapped)
        eventsSubject.send(.rotationVector(rotationVector))

        // Calibrated magnetic field comes directly from CMDeviceMotion (µT).
        let calibratedField = motion.magneticField
        eventsSubject.send(.magneticField(
            x: Float(calibratedField.field.x),
            y: Float(calibratedField.field.y),
            z: Float(calibratedField.field.z)
        ))

        // Map CoreMotion calibration accuracy unless heading updates already supply it.
        let calibrationAccuracy = mapCalibrationAccuracy(calibratedField.accuracy)
        eventsSubject.send(.accuracy(calibrationAccuracy))
    }

    /// Maps CoreMotion's `CMMagneticFieldCalibrationAccuracy` to `SensorAccuracy`.
    public func mapCalibrationAccuracy(_ accuracy: CMMagneticFieldCalibrationAccuracy) -> SensorAccuracy {
        switch accuracy {
        case .uncalibrated:
            return .noContact
        case .low:
            return .low
        case .medium:
            return .medium
        case .high:
            return .high
        @unknown default:
            return .unreliable
        }
    }

    private func rotateMatrixAroundZ(_ r: [Float], radians: Float) -> [Float] {
        let c = cos(radians)
        let s = sin(radians)
        var out = r
        // Apply Rz(radians) * r
        for col in 0..<3 {
            let row0 = r[col]
            let row1 = r[3 + col]
            out[col] = c * row0 - s * row1
            out[3 + col] = s * row0 + c * row1
        }
        return out
    }

    /// Converts a 9-element orthonormal row-major 3x3 rotation matrix into a 3-element rotation vector
    /// `(q1, q2, q3)` compatible with `MathUtils.rotationMatrixFromVector` using Shepperd's method.
    private func rotationVectorFromMatrix(_ m: [Float]) -> RotationVector {
        let m00 = m[0], m01 = m[1], m02 = m[2]
        let m10 = m[3], m11 = m[4], m12 = m[5]
        let m20 = m[6], m21 = m[7], m22 = m[8]
        let trace = m00 + m11 + m22

        var q0: Float
        var q1: Float
        var q2: Float
        var q3: Float

        if trace > 0 {
            let s = sqrt(trace + 1.0) * 2.0
            q0 = 0.25 * s
            q1 = (m21 - m12) / s
            q2 = (m02 - m20) / s
            q3 = (m10 - m01) / s
        } else if m00 > m11 && m00 > m22 {
            let s = sqrt(1.0 + m00 - m11 - m22) * 2.0
            q0 = (m21 - m12) / s
            q1 = 0.25 * s
            q2 = (m01 + m10) / s
            q3 = (m02 + m20) / s
        } else if m11 > m22 {
            let s = sqrt(1.0 + m11 - m00 - m22) * 2.0
            q0 = (m02 - m20) / s
            q1 = (m01 + m10) / s
            q2 = 0.25 * s
            q3 = (m12 + m21) / s
        } else {
            let s = sqrt(1.0 + m22 - m00 - m11) * 2.0
            q0 = (m10 - m01) / s
            q1 = (m02 + m20) / s
            q2 = (m12 + m21) / s
            q3 = 0.25 * s
        }

        if q0 < 0 {
            q0 = -q0
            q1 = -q1
            q2 = -q2
            q3 = -q3
        }
        return RotationVector(x: q1, y: q2, z: q3)
    }

    /// Reads the active window scene interface orientation and maps it to `DisplayRotation`.
    public func currentDisplayRotation() -> DisplayRotation {
        if Thread.isMainThread {
            return currentDisplayRotationOnMain()
        }
        return DispatchQueue.main.sync { [weak self] in
            self?.currentDisplayRotationOnMain() ?? .rotation0
        }
    }

    private func currentDisplayRotationOnMain() -> DisplayRotation {
        let orientation: UIInterfaceOrientation
        if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            orientation = scene.interfaceOrientation
        } else {
            orientation = .portrait
        }

        switch orientation {
        case .landscapeLeft:
            return .rotation90
        case .landscapeRight:
            return .rotation270
        case .portraitUpsideDown:
            return .rotation180
        default:
            return .rotation0
        }
    }

    // MARK: - CLLocationManagerDelegate

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            authSubject.send(.authorized)
            if isLocationRequested {
                requestLocation()
            }
        case .denied, .restricted:
            authSubject.send(.denied)
        case .notDetermined:
            authSubject.send(.notDetermined)
        @unknown default:
            authSubject.send(.denied)
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last {
            publishLocation(location)
        }
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        _ = error
        // If location request failed while authorized, report not present via error event.
        if (error as NSError).code != CLError.denied.rawValue {
            eventsSubject.send(.error(.noLocationProviderAvailable))
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        headingLock.lock()
        if newHeading.magneticHeading >= 0 {
            latestMagneticHeadingDegrees = newHeading.magneticHeading
        }
        if newHeading.trueHeading >= 0 {
            latestTrueHeadingDegrees = newHeading.trueHeading
        }
        latestHeadingAccuracyDegrees = newHeading.headingAccuracy
        headingLock.unlock()

        let accuracy = mapHeadingAccuracy(newHeading.headingAccuracy)
        eventsSubject.send(.accuracy(accuracy))
    }

    public func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        false
    }

    private func publishLocation(_ location: CLLocation) {
        locationAuthSubjectSendLocation(location)
    }

    private func locationAuthSubjectSendLocation(_ location: CLLocation) {
        // Emit location via a dedicated subject consumed by CompassViewModel.
        lastLocationSubject.send(GeoLocation(coreLocation: location))
    }

    private let lastLocationSubject = PassthroughSubject<GeoLocation, Never>()

    public var locationPublisher: AnyPublisher<GeoLocation, Never> {
        lastLocationSubject.eraseToAnyPublisher()
    }

    /// Maps iOS `CLHeading.headingAccuracy` (degrees) to `SensorAccuracy`.
    public func mapHeadingAccuracy(_ accuracyDegrees: Double) -> SensorAccuracy {
        if accuracyDegrees < 0 {
            return .unreliable
        } else if accuracyDegrees < 10.0 {
            return .high
        } else if accuracyDegrees < 20.0 {
            return .medium
        } else if accuracyDegrees < 35.0 {
            return .low
        } else {
            return .unreliable
        }
    }
}

/// Deterministic simulated sensor provider used for iOS Simulator UI tests and previews.
///
/// Configured through launch arguments (`--ui-test-mode`) and optional simulation parameters
/// (`--sim-yaw`, `--sim-pitch`, `--sim-accuracy`, `--sim-magnetic`, `--sim-location`).
public final class SimulatedCompassSensorProvider: CompassSensorProviding {
    private let eventsSubject = PassthroughSubject<SensorEvent, Never>()
    private let authSubject = CurrentValueSubject<LocationAuthState, Never>(.authorized)

    public var eventsPublisher: AnyPublisher<SensorEvent, Never> {
        eventsSubject.eraseToAnyPublisher()
    }

    public var locationAuthStatePublisher: AnyPublisher<LocationAuthState, Never> {
        authSubject.eraseToAnyPublisher()
    }

    private let initialYaw: Float
    private let initialPitch: Float
    private let initialAccuracy: SensorAccuracy?
    private let initialMagneticField: (x: Float, y: Float, z: Float)?
    private let initialLocation: GeoLocation?

    public init(
        yawDegrees: Float = 0,
        pitchDegrees: Float = 0,
        accuracy: SensorAccuracy? = nil,
        magneticField: (x: Float, y: Float, z: Float)? = nil,
        location: GeoLocation? = nil
    ) {
        self.initialYaw = yawDegrees
        self.initialPitch = pitchDegrees
        self.initialAccuracy = accuracy
        self.initialMagneticField = magneticField
        self.initialLocation = location
    }

    /// Builds a simulated provider from user-supplied launch arguments.
    public static func fromLaunchArguments(_ arguments: [String]) -> SimulatedCompassSensorProvider {
        func doubleValue(for prefix: String) -> Float? {
            for (index, arg) in arguments.enumerated() {
                if arg == prefix, index + 1 < arguments.count, let value = Float(arguments[index + 1]) {
                    return value
                }
                if arg.hasPrefix(prefix + "=") {
                    let raw = String(arg.dropFirst(prefix.count + 1))
                    return Float(raw)
                }
            }
            return nil
        }

        func stringValue(for prefix: String) -> String? {
            for (index, arg) in arguments.enumerated() {
                if arg == prefix, index + 1 < arguments.count {
                    return arguments[index + 1]
                }
                if arg.hasPrefix(prefix + "=") {
                    return String(arg.dropFirst(prefix.count + 1))
                }
            }
            return nil
        }

        let yaw = doubleValue(for: "--sim-yaw") ?? 0
        let pitch = doubleValue(for: "--sim-pitch") ?? 0

        var accuracy: SensorAccuracy?
        if let rawAccuracy = stringValue(for: "--sim-accuracy") {
            switch rawAccuracy.lowercased() {
            case "nocontact", "no_contact": accuracy = .noContact
            case "unreliable": accuracy = .unreliable
            case "low": accuracy = .low
            case "medium": accuracy = .medium
            case "high": accuracy = .high
            case "unknown": accuracy = .unknown
            default: accuracy = nil
            }
        }

        var magneticField: (Float, Float, Float)?
        if let rawMag = doubleValue(for: "--sim-magnetic") {
            magneticField = (0, 0, rawMag)
        }

        var location: GeoLocation?
        if let rawLoc = stringValue(for: "--sim-location") {
            let parts = rawLoc.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            if parts.count >= 2 {
                location = GeoLocation(
                    latitude: parts[0],
                    longitude: parts[1],
                    altitude: parts.count >= 3 ? parts[2] : 0.0,
                    timestampMilliseconds: 1_767_225_600_000
                )
            }
        }

        return SimulatedCompassSensorProvider(
            yawDegrees: yaw,
            pitchDegrees: pitch,
            accuracy: accuracy,
            magneticField: magneticField,
            location: location
        )
    }

    private let locationSubject = PassthroughSubject<GeoLocation, Never>()

    public var locationPublisher: AnyPublisher<GeoLocation, Never> {
        locationSubject.eraseToAnyPublisher()
    }

    /// Emits an explicit sensor accuracy update.
    public func sendAccuracy(_ accuracy: SensorAccuracy) {
        eventsSubject.send(.accuracy(accuracy))
    }

    /// Emits an explicit magnetic field vector update.
    public func sendMagneticField(x: Float, y: Float, z: Float) {
        eventsSubject.send(.magneticField(x: x, y: y, z: z))
    }

    /// Emits an explicit location fix.
    public func sendLocation(_ location: GeoLocation) {
        locationSubject.send(location)
    }

    public func start() {
        let matrix = Self.rotationMatrix(
            yawDegrees: Double(initialYaw) * .pi / 180.0,
            pitchDegrees: Double(initialPitch) * .pi / 180.0,
            rollDegrees: 0
        )
        let rv = Self.rotationVector(fromMatrix: matrix)
        eventsSubject.send(.rotationVector(rv))
        if let initialMagneticField {
            eventsSubject.send(.magneticField(
                x: initialMagneticField.x,
                y: initialMagneticField.y,
                z: initialMagneticField.z
            ))
        }
        if let initialAccuracy {
            eventsSubject.send(.accuracy(initialAccuracy))
        }
    }

    public func stop() {}

    public func requestLocationPermission() {
        authSubject.send(.authorized)
    }

    public func requestLocation() {
        authSubject.send(.authorized)
        if let initialLocation {
            locationSubject.send(initialLocation)
        }
    }

    /// Sends an explicit rotation matrix directly (for live UI tests).
    public func sendRotationMatrix(_ matrix: [Float]) {
        let rv = Self.rotationVector(fromMatrix: matrix)
        eventsSubject.send(.rotationVector(rv))
    }

    private static func rotationVector(fromMatrix m: [Float]) -> RotationVector {
        let m00 = m[0], m01 = m[1], m02 = m[2]
        let m10 = m[3], m11 = m[4], m12 = m[5]
        let m20 = m[6], m21 = m[7], m22 = m[8]
        let trace = m00 + m11 + m22

        var q0: Float
        var q1: Float
        var q2: Float
        var q3: Float

        if trace > 0 {
            let s = sqrt(trace + 1.0) * 2.0
            q0 = 0.25 * s
            q1 = (m21 - m12) / s
            q2 = (m02 - m20) / s
            q3 = (m10 - m01) / s
        } else if m00 > m11 && m00 > m22 {
            let s = sqrt(1.0 + m00 - m11 - m22) * 2.0
            q0 = (m21 - m12) / s
            q1 = 0.25 * s
            q2 = (m01 + m10) / s
            q3 = (m02 + m20) / s
        } else if m11 > m22 {
            let s = sqrt(1.0 + m11 - m00 - m22) * 2.0
            q0 = (m02 - m20) / s
            q1 = (m01 + m10) / s
            q2 = 0.25 * s
            q3 = (m12 + m21) / s
        } else {
            let s = sqrt(1.0 + m22 - m00 - m11) * 2.0
            q0 = (m10 - m01) / s
            q1 = (m02 + m20) / s
            q2 = (m12 + m21) / s
            q3 = 0.25 * s
        }

        if q0 < 0 {
            q0 = -q0
            q1 = -q1
            q2 = -q2
            q3 = -q3
        }
        return RotationVector(x: q1, y: q2, z: q3)
    }

    private static func rotationMatrix(yawDegrees: Double, pitchDegrees: Double, rollDegrees: Double) -> [Float] {
        func rotZ(_ a: Double) -> [Float] {
            [Float(cos(a)), Float(sin(a)), 0, Float(-sin(a)), Float(cos(a)), 0, 0, 0, 1]
        }
        func rotX(_ p: Double) -> [Float] {
            [1, 0, 0, 0, Float(cos(p)), Float(sin(p)), 0, Float(-sin(p)), Float(cos(p))]
        }
        func rotY(_ r: Double) -> [Float] {
            [Float(cos(r)), 0, Float(sin(r)), 0, 1, 0, Float(-sin(r)), 0, Float(cos(r))]
        }
        func mul(_ a: [Float], _ b: [Float]) -> [Float] {
            var res = [Float](repeating: 0, count: 9)
            for row in 0..<3 {
                for col in 0..<3 {
                    var sum: Float = 0
                    for k in 0..<3 {
                        sum += a[row * 3 + k] * b[k * 3 + col]
                    }
                    res[row * 3 + col] = sum
                }
            }
            return res
        }
        return mul(mul(rotZ(yawDegrees), rotX(pitchDegrees)), rotY(rollDegrees))
    }
}
