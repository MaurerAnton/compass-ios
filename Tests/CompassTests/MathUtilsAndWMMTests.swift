// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - MathUtilsTest.kt & MathUtilsInstrumentedTest.kt

import XCTest
@testable import CompassCore

final class MathUtilsAndWMMTests: XCTestCase {

    // MARK: - getClosestNumberFromInterval (from MathUtilsTest.kt)

    func testGetClosestNumberFromInterval() {
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.0, interval: 1.0))
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.1, interval: 1.0))
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.4, interval: 1.0))
        XCTAssertEqual(1.0, MathUtils.getClosestNumberFromInterval(number: 0.5, interval: 1.0))
        XCTAssertEqual(1.0, MathUtils.getClosestNumberFromInterval(number: 0.9, interval: 1.0))
        XCTAssertEqual(1.0, MathUtils.getClosestNumberFromInterval(number: 1.0, interval: 1.0))
        XCTAssertEqual(1.0, MathUtils.getClosestNumberFromInterval(number: 1.4, interval: 1.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 1.5, interval: 1.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 1.9, interval: 1.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 2.0, interval: 1.0))

        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.0, interval: 2.0))
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.1, interval: 2.0))
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.9, interval: 2.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 1.0, interval: 2.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 2.0, interval: 2.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 2.4, interval: 2.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 2.5, interval: 2.0))
        XCTAssertEqual(2.0, MathUtils.getClosestNumberFromInterval(number: 2.9, interval: 2.0))
        XCTAssertEqual(4.0, MathUtils.getClosestNumberFromInterval(number: 3.0, interval: 2.0))
        XCTAssertEqual(4.0, MathUtils.getClosestNumberFromInterval(number: 3.9, interval: 2.0))
        XCTAssertEqual(4.0, MathUtils.getClosestNumberFromInterval(number: 4.0, interval: 2.0))

        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.0, interval: 0.2))
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.01, interval: 0.2))
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 0.09, interval: 0.2))
        XCTAssertEqual(0.2, MathUtils.getClosestNumberFromInterval(number: 0.1, interval: 0.2))
        XCTAssertEqual(0.2, MathUtils.getClosestNumberFromInterval(number: 0.2, interval: 0.2))
        XCTAssertEqual(0.2, MathUtils.getClosestNumberFromInterval(number: 0.24, interval: 0.2))
        XCTAssertEqual(0.2, MathUtils.getClosestNumberFromInterval(number: 0.25, interval: 0.2))
        XCTAssertEqual(0.2, MathUtils.getClosestNumberFromInterval(number: 0.29, interval: 0.2))
        XCTAssertEqual(0.4, MathUtils.getClosestNumberFromInterval(number: 0.30, interval: 0.2))
        XCTAssertEqual(0.4, MathUtils.getClosestNumberFromInterval(number: 0.39, interval: 0.2))
        XCTAssertEqual(0.4, MathUtils.getClosestNumberFromInterval(number: 0.40, interval: 0.2))
    }

    func testGetClosestNumberFromIntervalZeroIntervalReturnsZero() {
        XCTAssertEqual(0.0, MathUtils.getClosestNumberFromInterval(number: 42.0, interval: 0.0))
    }

    // MARK: - isAzimuthBetweenTwoPoints (from MathUtilsTest.kt)

    func testIsAzimuthBetweenTwoPoints() {
        XCTAssertTrue(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(10), pointA: Azimuth(0), pointB: Azimuth(20)))
        XCTAssertTrue(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(20), pointA: Azimuth(10), pointB: Azimuth(30)))

        XCTAssertFalse(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(180), pointA: Azimuth(0), pointB: Azimuth(20)))
        XCTAssertFalse(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(180), pointA: Azimuth(10), pointB: Azimuth(30)))

        XCTAssertTrue(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(359), pointA: Azimuth(358), pointB: Azimuth(2)))
        XCTAssertTrue(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(0), pointA: Azimuth(358), pointB: Azimuth(2)))
        XCTAssertTrue(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(1), pointA: Azimuth(358), pointB: Azimuth(2)))

        XCTAssertFalse(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(357), pointA: Azimuth(358), pointB: Azimuth(2)))
        XCTAssertFalse(MathUtils.isAzimuthBetweenTwoPoints(azimuth: Azimuth(3), pointA: Azimuth(358), pointB: Azimuth(2)))
    }

    // MARK: - World Magnetic Model (from MathUtilsInstrumentedTest.kt)

    func testExpectedMagneticFieldStrengthInBerlin() {
        let location = GeoLocation(
            latitude: 52.52,
            longitude: 13.405,
            altitude: 0.0,
            timestampMilliseconds: 1_767_225_600_000 // 2026-01-01T00:00:00Z
        )
        // WMM total intensity in Berlin is about 49.7 µT; the tolerance absorbs model versions.
        XCTAssertEqual(49.7, MathUtils.getExpectedMagneticFieldStrength(location: location), accuracy: 1.0)
    }

    func testMagneticDeclinationInBerlinIsEastPositive() {
        let berlin = GeoLocation(
            latitude: 52.52,
            longitude: 13.405,
            altitude: 0.0,
            timestampMilliseconds: 1_767_225_600_000
        )
        // Magnetic declination in Berlin (2026) is approximately +5.3° (east positive).
        let declination = MathUtils.getMagneticDeclination(location: berlin)
        XCTAssertEqual(5.3, declination, accuracy: 1.0)
    }

    func testMagneticDeclinationInQuitoIsWestNegative() {
        let quito = GeoLocation(
            latitude: -0.1807,
            longitude: -78.4678,
            altitude: 2850.0,
            timestampMilliseconds: 1_767_225_600_000
        )
        let declination = MathUtils.getMagneticDeclination(location: quito)
        XCTAssertLessThan(declination, 0.0)
        XCTAssertEqual(-4.9, declination, accuracy: 1.5)
    }

    func testMagneticDeclinationInSydneyIsEastPositive() {
        let sydney = GeoLocation(
            latitude: -33.8688,
            longitude: 151.2093,
            altitude: 0.0,
            timestampMilliseconds: 1_767_225_600_000
        )
        let declination = MathUtils.getMagneticDeclination(location: sydney)
        XCTAssertEqual(12.9, declination, accuracy: 1.5)
    }

    func testWorldMagneticModelComponentsAndMagnitudeConsistency() {
        let berlin = GeoLocation(
            latitude: 52.52,
            longitude: 13.405,
            altitude: 0.0,
            timestampMilliseconds: 1_767_225_600_000
        )
        let result = WorldMagneticModel.compute(for: berlin)
        let horizontal = hypot(result.northComponentNanoTesla, result.eastComponentNanoTesla)
        XCTAssertEqual(horizontal, result.horizontalIntensityNanoTesla, accuracy: 0.1)
        let total = sqrt(
            result.northComponentNanoTesla * result.northComponentNanoTesla
                + result.eastComponentNanoTesla * result.eastComponentNanoTesla
                + result.downComponentNanoTesla * result.downComponentNanoTesla
        )
        XCTAssertEqual(total, result.totalIntensityNanoTesla, accuracy: 0.1)
        // Declination should be positive east when eastComponent > 0
        XCTAssertGreaterThan(result.eastComponentNanoTesla, 0)
        XCTAssertGreaterThan(result.declination, 0)
    }

    // MARK: - Rotation vector -> matrix -> remapping (MathUtils.kt)

    func testRotationVectorIdentityGivesIdentityMatrix() {
        let matrix = MathUtils.remappedRotationMatrix(
            rotationVector: RotationVector(x: 0, y: 0, z: 0),
            displayRotation: .rotation0
        )
        let expected: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
        for i in 0..<9 {
            XCTAssertEqual(expected[i], matrix[i], accuracy: 1e-5)
        }
    }

    func testRemappingDisplayRotation90RotatesAxes() throws {
        // Flat facing North (identity) remapped for ROTATION_90 should yield +90° azimuth
        // because SensorManager.remapCoordinateSystem(R, AXIS_Y, AXIS_MINUS_X) swaps X/Y for landscape.
        let identityRemapped = MathUtils.remapRotationMatrix(
            [1, 0, 0, 0, 1, 0, 0, 0, 1],
            displayRotation: .rotation90
        )
        let reading90 = try CompassReadingCalculator.next(
            previous: .initial,
            r: identityRemapped,
            declinationDegrees: 0
        )
        XCTAssertEqual(90.0, reading90.azimuth.degrees, accuracy: 0.5)

        let identityRemapped270 = MathUtils.remapRotationMatrix(
            [1, 0, 0, 0, 1, 0, 0, 0, 1],
            displayRotation: .rotation270
        )
        let reading270 = try CompassReadingCalculator.next(
            previous: .initial,
            r: identityRemapped270,
            declinationDegrees: 0
        )
        XCTAssertEqual(270.0, reading270.azimuth.degrees, accuracy: 0.5)

        let identityRemapped180 = MathUtils.remapRotationMatrix(
            [1, 0, 0, 0, 1, 0, 0, 0, 1],
            displayRotation: .rotation180
        )
        let reading180 = try CompassReadingCalculator.next(
            previous: .initial,
            r: identityRemapped180,
            declinationDegrees: 0
        )
        XCTAssertEqual(180.0, reading180.azimuth.degrees, accuracy: 0.5)
    }

    func testFormatMagneticFieldStrength() {
        XCTAssertEqual("48\u{00A0}µT", MathUtils.formatMagneticFieldStrength(48.2))
        XCTAssertEqual("50\u{00A0}µT", MathUtils.formatMagneticFieldStrength(49.6))
    }

    func testHapticTrackerFiresEveryTwoDegreeMarkAndSilencesOnDisable() {
        var tracker = CompassHapticTracker()
        // First enable seeds silently
        XCTAssertFalse(tracker.update(enabled: true, bearing: Azimuth(0)))
        // Moving within ±2° around 0° does not fire
        XCTAssertFalse(tracker.update(enabled: true, bearing: Azimuth(1)))
        XCTAssertFalse(tracker.update(enabled: true, bearing: Azimuth(358)))
        // Crossing past ±2° fires and advances mark to 4°
        XCTAssertTrue(tracker.update(enabled: true, bearing: Azimuth(3.5)))
        XCTAssertFalse(tracker.update(enabled: true, bearing: Azimuth(4.5)))
        // Disable clears reference point so re-enable does not burst
        XCTAssertFalse(tracker.update(enabled: false, bearing: Azimuth(10)))
        XCTAssertFalse(tracker.update(enabled: true, bearing: Azimuth(180)))
        XCTAssertFalse(tracker.update(enabled: true, bearing: Azimuth(180.5)))
    }
}
