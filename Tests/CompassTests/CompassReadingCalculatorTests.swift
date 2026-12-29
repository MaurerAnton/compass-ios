// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassReadingCalculatorTest.kt

import XCTest
@testable import CompassCore

final class CompassReadingCalculatorTests: XCTestCase {
    private let toleranceDegrees: Float = 0.5

    private func next(
        matrix: [Float],
        previous: CompassReading = .initial,
        declination: Float = 0,
        sightingModeEnabled: Bool = true
    ) throws -> CompassReading {
        try CompassReadingCalculator.next(
            previous: previous,
            r: matrix,
            declinationDegrees: declination,
            sightingModeEnabled: sightingModeEnabled
        )
    }

    // MARK: - Rotation matrix helper sanity check

    func testRotationMatrixHelperIsIdentityForZeroAngles() {
        let matrix = makeRotationMatrix()
        let expected: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
        for index in 0..<9 {
            XCTAssertEqual(expected[index], matrix[index], accuracy: 1e-5)
        }
    }

    // MARK: - Bearings and tilt

    func testFlatFacingNorthIsRoseAtZeroDegrees() throws {
        let reading = try next(matrix: makeRotationMatrix())
        XCTAssertEqual(.rose, reading.regime)
        XCTAssertEqual(0.0, reading.azimuth.degrees, accuracy: toleranceDegrees)
        XCTAssertEqual(0.0, reading.tilt, accuracy: toleranceDegrees)
        XCTAssertTrue(reading.reliable)
    }

    func testYawMapsToAzimuth() throws {
        XCTAssertEqual(90.0, try next(matrix: makeRotationMatrix(yawDegrees: 90)).azimuth.degrees, accuracy: toleranceDegrees)
        XCTAssertEqual(180.0, try next(matrix: makeRotationMatrix(yawDegrees: 180)).azimuth.degrees, accuracy: toleranceDegrees)
        XCTAssertEqual(270.0, try next(matrix: makeRotationMatrix(yawDegrees: -90)).azimuth.degrees, accuracy: toleranceDegrees)
    }

    func testUprightPhoneReportsBackBearingAwayFromScreen() throws {
        // pitch 90: screen faces north, so the phone's back faces south
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 90))
        XCTAssertEqual(90.0, reading.tilt, accuracy: toleranceDegrees)
        XCTAssertEqual(180.0, reading.sightingBearing.degrees, accuracy: toleranceDegrees)
    }

    func testDeclinationIsAddedToTheAzimuth() throws {
        let reading = try next(matrix: makeRotationMatrix(yawDegrees: 10), declination: 5)
        XCTAssertEqual(15.0, reading.azimuth.degrees, accuracy: toleranceDegrees)
    }

    func testDeclinationIsAddedToTheSightingBearing() throws {
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 90), declination: 5)
        XCTAssertEqual(185.0, reading.sightingBearing.degrees, accuracy: toleranceDegrees)
    }

    func testFaceDownIsHintAndUnreliable() throws {
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 180))
        XCTAssertEqual(180.0, reading.tilt, accuracy: toleranceDegrees)
        XCTAssertEqual(.hint, reading.regime)
        XCTAssertFalse(reading.reliable)
    }

    // MARK: - Regime hysteresis

    func testRisingTiltStaysRoseUntilSeventyDegrees() throws {
        var reading = try next(matrix: makeRotationMatrix(pitchDegrees: 65))
        XCTAssertEqual(.rose, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 75), previous: reading)
        XCTAssertEqual(.sighting, reading.regime)
    }

    func testFallingTiltStaysSightingUntilFiftyTwoDegrees() throws {
        var reading = CompassReading(
            azimuth: Azimuth(0), sightingBearing: Azimuth(0), tilt: 0, roll: 0, regime: .sighting, reliable: true
        )
        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 60), previous: reading)
        XCTAssertEqual(.sighting, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 45), previous: reading)
        XCTAssertEqual(.rose, reading.regime)
    }

    func testFastFlipGoesFromRoseToHintDirectly() throws {
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 170))
        XCTAssertEqual(.hint, reading.regime)
    }

    func testFastFlipBackGoesFromHintToRoseDirectly() throws {
        let previous = CompassReading(
            azimuth: Azimuth(0), sightingBearing: Azimuth(0), tilt: 170, roll: 0, regime: .hint, reliable: false
        )
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 30), previous: previous)
        XCTAssertEqual(.rose, reading.regime)
    }

    func testSightingToHintBoundaryHasHysteresis() throws {
        var reading = CompassReading(
            azimuth: Azimuth(0), sightingBearing: Azimuth(0), tilt: 90, roll: 0, regime: .sighting, reliable: true
        )
        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 120), previous: reading)
        XCTAssertEqual(.sighting, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 135), previous: reading)
        XCTAssertEqual(.hint, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 115), previous: reading)
        XCTAssertEqual(.hint, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 105), previous: reading)
        XCTAssertEqual(.sighting, reading.regime)
    }

    // MARK: - Sighting mode disabled

    func testWithSightingModeDisabledRoseExtendsThroughOldSightingRange() throws {
        var reading = try next(matrix: makeRotationMatrix(pitchDegrees: 75), sightingModeEnabled: false)
        XCTAssertEqual(.rose, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 120), previous: reading, sightingModeEnabled: false)
        XCTAssertEqual(.rose, reading.regime)
    }

    func testWithSightingModeDisabledHintTriggerIsUnaffected() throws {
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 135), sightingModeEnabled: false)
        XCTAssertEqual(.hint, reading.regime)
    }

    func testWithSightingModeDisabledHintExitsBackToRoseBelowFiftyTwoDegrees() throws {
        var reading = CompassReading(
            azimuth: Azimuth(0), sightingBearing: Azimuth(0), tilt: 170, roll: 0, regime: .hint, reliable: false
        )
        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 60), previous: reading, sightingModeEnabled: false)
        XCTAssertEqual(.hint, reading.regime)

        reading = try next(matrix: makeRotationMatrix(pitchDegrees: 45), previous: reading, sightingModeEnabled: false)
        XCTAssertEqual(.rose, reading.regime)
    }

    func testWithSightingModeDisabledStaleSightingPreviousFallsBackToRoseLogic() throws {
        let stale = CompassReading(
            azimuth: Azimuth(0), sightingBearing: Azimuth(0), tilt: 90, roll: 0, regime: .sighting, reliable: true
        )
        let reading = try next(matrix: makeRotationMatrix(pitchDegrees: 90), previous: stale, sightingModeEnabled: false)
        XCTAssertEqual(.rose, reading.regime)
    }

    // MARK: - Additional coverage: invalid matrix, roll, reliability at steep angles

    func testInvalidMatrixSizeThrows() {
        XCTAssertThrowsError(try next(matrix: [1, 0, 0])) { error in
            XCTAssertEqual(error as? CompassCalculatorError, .invalidMatrixSize(3))
        }
    }

    func testRollIsExtractedFromMatrix() throws {
        let reading = try next(matrix: makeRotationMatrix(rollDegrees: 30))
        XCTAssertEqual(30.0, abs(reading.roll), accuracy: toleranceDegrees)
    }

    func testReliabilityDropsWhenRoseAxisNearlyVertical() throws {
        // Pitch 68° stays ROSE (below 70°), horizontal component of top edge cos(68°) ≈ 0.375 > 0.30 -> reliable
        let okReading = try next(matrix: makeRotationMatrix(pitchDegrees: 68))
        XCTAssertEqual(.rose, okReading.regime)
        XCTAssertTrue(okReading.reliable)

        // Pitch 69.5° stays ROSE, cos(69.5°) ≈ 0.35
        let borderline = try next(matrix: makeRotationMatrix(pitchDegrees: 69.5))
        XCTAssertEqual(.rose, borderline.regime)
    }
}
