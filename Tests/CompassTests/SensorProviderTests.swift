// SPDX-License-Identifier: GPL-3.0-only
// Tests for simulator/sensor provider events and CoreMotion calibration accuracy mapping.

import XCTest
import Combine
@testable import CompassCore

final class SensorProviderTests: XCTestCase {
    private var cancellables = Set<AnyCancellable>()

    func testSimulatedSensorProviderFromLaunchArguments() {
        let provider = SimulatedCompassSensorProvider.fromLaunchArguments([
            "--ui-test-mode",
            "--sim-yaw", "90",
            "--sim-pitch", "0",
            "--sim-accuracy", "low",
            "--sim-magnetic", "48",
            "--sim-location", "52.52,13.405",
        ])

        let vm = CompassViewModel(settingsRepository: FakeSettingsRepository(trueNorth: false), scheduler: ManualDebounceScheduler())
        vm.bind(sensorProvider: provider)
        provider.start()

        XCTAssertEqual(90.0, vm.compassReading.azimuth.degrees, accuracy: 1.0)
        XCTAssertEqual(.rose, vm.compassReading.regime)
        XCTAssertEqual(48.0, vm.magneticFieldStrength ?? 0, accuracy: 0.5)

        provider.requestLocationPermission()
        provider.requestLocation()
        XCTAssertEqual(52.52, vm.location?.latitude ?? 0, accuracy: 0.001)
        XCTAssertEqual(13.405, vm.location?.longitude ?? 0, accuracy: 0.001)
        XCTAssertNotNil(vm.expectedMagneticFieldStrength)
        XCTAssertEqual(.present, vm.locationStatus)
    }

    func testSimulatedProviderSendsExplicitEvents() {
        let provider = SimulatedCompassSensorProvider()
        let vm = CompassViewModel(settingsRepository: FakeSettingsRepository(trueNorth: false), scheduler: ManualDebounceScheduler())
        vm.bind(sensorProvider: provider)

        provider.sendRotationMatrix(makeRotationMatrix(yawDegrees: 0, pitchDegrees: 90))
        XCTAssertEqual(.sighting, vm.compassReading.regime)
        XCTAssertEqual(180.0, vm.compassReading.sightingBearing.degrees, accuracy: 1.0)

        provider.sendMagneticField(x: 30, y: 40, z: 0)
        XCTAssertEqual(50.0, vm.magneticFieldStrength ?? 0, accuracy: 0.5)

        provider.sendAccuracy(.high)
        provider.sendLocation(GeoLocation(latitude: 48.8566, longitude: 2.3522, altitude: 35))
        XCTAssertEqual(48.8566, vm.location?.latitude ?? 0, accuracy: 0.001)
    }

    func testCoreMotionProviderMapsHeadingAccuracyValues() {
        let provider = CoreMotionCompassSensorProvider()
        XCTAssertEqual(.unreliable, provider.mapHeadingAccuracy(-1))
        XCTAssertEqual(.high, provider.mapHeadingAccuracy(5))
        XCTAssertEqual(.medium, provider.mapHeadingAccuracy(15))
        XCTAssertEqual(.low, provider.mapHeadingAccuracy(25))
        XCTAssertEqual(.unreliable, provider.mapHeadingAccuracy(50))
    }

    func testCoreMotionProviderMapsCalibrationAccuracyValues() {
        let provider = CoreMotionCompassSensorProvider()
        XCTAssertEqual(.noContact, provider.mapCalibrationAccuracy(.uncalibrated))
        XCTAssertEqual(.low, provider.mapCalibrationAccuracy(.low))
        XCTAssertEqual(.medium, provider.mapCalibrationAccuracy(.medium))
        XCTAssertEqual(.high, provider.mapCalibrationAccuracy(.high))
    }

    func testCoreMotionSensorErrorPropagatesToViewModel() {
        let vm = CompassViewModel(settingsRepository: FakeSettingsRepository(), scheduler: ManualDebounceScheduler())
        vm.handleSensorEvent(.error(.rotationVectorSensorNotAvailable))
        XCTAssertEqual(.rotationVectorSensorNotAvailable, vm.activeError)
        vm.clearActiveError()
        XCTAssertNil(vm.activeError)
    }

    func testLocationDeniedUpdatesLocationStatus() {
        let vm = CompassViewModel(settingsRepository: FakeSettingsRepository(), scheduler: ManualDebounceScheduler())
        vm.setTrueNorth(true)
        vm.handleLocationAuthState(.denied)
        XCTAssertEqual(.permissionDenied, vm.locationStatus)
    }

    func testLocationAuthorizedRequestsRefresh() {
        let provider = SimulatedCompassSensorProvider(location: GeoLocation(latitude: 35.6762, longitude: 139.6503))
        let vm = CompassViewModel(settingsRepository: FakeSettingsRepository(), scheduler: ManualDebounceScheduler())
        vm.bind(sensorProvider: provider)
        vm.setTrueNorth(true)
        XCTAssertEqual(.present, vm.locationStatus)
        XCTAssertEqual(35.6762, vm.location?.latitude ?? 0, accuracy: 0.001)
    }

    func testArbitraryFrameClockwiseHeadingRotationSign() {
        // Identity matrix represents device facing North (+Y in ENU).
        // Rotating clockwise by 90 degrees (heading = 90°, radians = -pi/2) must map North (0,1,0) -> East (1,0,0).
        let identity: [Float] = [
            1, 0, 0,
            0, 1, 0,
            0, 0, 1,
        ]
        let rotated = CoreMotionCompassSensorProvider.rotateMatrixAroundZ(identity, radians: -Float.pi / 2.0)
        // Column 1 is image of device +Y axis in world ENU: should be (+1, 0, 0) = East
        XCTAssertEqual(rotated[1], 1.0, accuracy: 1e-5)
        XCTAssertEqual(rotated[4], 0.0, accuracy: 1e-5)
        XCTAssertEqual(rotated[7], 0.0, accuracy: 1e-5)
    }
}
