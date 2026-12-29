// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - AzimuthTest.kt & AppNightModeTest.kt

import XCTest
@testable import CompassCore

final class AzimuthTests: XCTestCase {

    func testAzimuthThrowsWhenDegreesAreNegativeInfinity() {
        XCTAssertThrowsError(try Azimuth.checked(-Float.infinity))
    }

    func testAzimuthThrowsWhenDegreesArePositiveInfinity() {
        XCTAssertThrowsError(try Azimuth.checked(Float.infinity))
    }

    func testAzimuthThrowsWhenDegreesAreNotANumber() {
        XCTAssertThrowsError(try Azimuth.checked(Float.nan))
    }

    func testNormalizationKeepsValue() {
        XCTAssertEqual(0.0, Azimuth(0.0).degrees)
        XCTAssertEqual(90.0, Azimuth(90.0).degrees)
        XCTAssertEqual(180.0, Azimuth(180.0).degrees)
        XCTAssertEqual(270.0, Azimuth(270.0).degrees)
    }

    func testNormalizationHandlesValuesAboveTheRange() {
        XCTAssertEqual(Azimuth(0.0), Azimuth(360.0))
        XCTAssertEqual(Azimuth(90.0), Azimuth(450.0))
        XCTAssertEqual(Azimuth(180.0), Azimuth(540.0))
        XCTAssertEqual(Azimuth(270.0), Azimuth(630.0))
    }

    func testNormalizationHandlesValuesUnderTheRange() {
        XCTAssertEqual(Azimuth(270.0), Azimuth(-90.0))
        XCTAssertEqual(Azimuth(180.0), Azimuth(-180.0))
        XCTAssertEqual(Azimuth(90.0), Azimuth(-270.0))
        XCTAssertEqual(Azimuth(0.0), Azimuth(-360.0))
    }

    func testNormalizationPrecision() {
        let delta: Float = 0.0001
        XCTAssertEqual(0.012345678, Azimuth(360.01236).degrees, accuracy: delta)
        XCTAssertEqual(90.012344, Azimuth(450.01236).degrees, accuracy: delta)
        XCTAssertEqual(180.01234, Azimuth(540.0123).degrees, accuracy: delta)
        XCTAssertEqual(270.01236, Azimuth(630.0123).degrees, accuracy: delta)
    }

    func testNormalizeAngleHandlesSpecialCases() {
        XCTAssertEqual(0.0, Azimuth(Float.leastNonzeroMagnitude).degrees, accuracy: 0.0001)
        XCTAssertEqual(0.0, Azimuth(Float.greatestFiniteMagnitude).degrees, accuracy: 0.0001)
    }

    func testRoundedDegrees() {
        XCTAssertEqual(0, Azimuth(0.0).roundedDegrees)
        XCTAssertEqual(0, Azimuth(0.1).roundedDegrees)
        XCTAssertEqual(0, Azimuth(0.2).roundedDegrees)
        XCTAssertEqual(0, Azimuth(0.3).roundedDegrees)
        XCTAssertEqual(0, Azimuth(0.4).roundedDegrees)
        XCTAssertEqual(1, Azimuth(0.5).roundedDegrees)
        XCTAssertEqual(1, Azimuth(0.6).roundedDegrees)
        XCTAssertEqual(1, Azimuth(0.7).roundedDegrees)
        XCTAssertEqual(1, Azimuth(0.8).roundedDegrees)
        XCTAssertEqual(1, Azimuth(0.9).roundedDegrees)
        XCTAssertEqual(1, Azimuth(1.0).roundedDegrees)

        XCTAssertEqual(359, Azimuth(359.0).roundedDegrees)
        XCTAssertEqual(359, Azimuth(359.1).roundedDegrees)
        XCTAssertEqual(359, Azimuth(359.2).roundedDegrees)
        XCTAssertEqual(359, Azimuth(359.3).roundedDegrees)
        XCTAssertEqual(359, Azimuth(359.4).roundedDegrees)
        XCTAssertEqual(0, Azimuth(359.5).roundedDegrees)
        XCTAssertEqual(0, Azimuth(359.6).roundedDegrees)
        XCTAssertEqual(0, Azimuth(359.7).roundedDegrees)
        XCTAssertEqual(0, Azimuth(359.8).roundedDegrees)
        XCTAssertEqual(0, Azimuth(359.9).roundedDegrees)
        XCTAssertEqual(0, Azimuth(360.0).roundedDegrees)
    }

    func testCardinalDirection() {
        XCTAssertEqual(.north, Azimuth(0.0).cardinalDirection)
        XCTAssertEqual(.northNortheast, Azimuth(22.5).cardinalDirection)
        XCTAssertEqual(.northeast, Azimuth(45.0).cardinalDirection)
        XCTAssertEqual(.eastNortheast, Azimuth(67.5).cardinalDirection)
        XCTAssertEqual(.east, Azimuth(90.0).cardinalDirection)
        XCTAssertEqual(.eastSoutheast, Azimuth(112.5).cardinalDirection)
        XCTAssertEqual(.southeast, Azimuth(135.0).cardinalDirection)
        XCTAssertEqual(.southSoutheast, Azimuth(157.5).cardinalDirection)
        XCTAssertEqual(.south, Azimuth(180.0).cardinalDirection)
        XCTAssertEqual(.southSouthwest, Azimuth(202.5).cardinalDirection)
        XCTAssertEqual(.southwest, Azimuth(225.0).cardinalDirection)
        XCTAssertEqual(.westSouthwest, Azimuth(247.5).cardinalDirection)
        XCTAssertEqual(.west, Azimuth(270.0).cardinalDirection)
        XCTAssertEqual(.westNorthwest, Azimuth(292.5).cardinalDirection)
        XCTAssertEqual(.northwest, Azimuth(315.0).cardinalDirection)
        XCTAssertEqual(.northNorthwest, Azimuth(337.5).cardinalDirection)
    }

    func testCardinalDirectionJunctions() {
        XCTAssertEqual(.north, Azimuth(348.75).cardinalDirection)
        XCTAssertEqual(.northNortheast, Azimuth(11.25).cardinalDirection)
        XCTAssertEqual(.northeast, Azimuth(33.75).cardinalDirection)
        XCTAssertEqual(.eastNortheast, Azimuth(56.25).cardinalDirection)
        XCTAssertEqual(.east, Azimuth(78.75).cardinalDirection)
        XCTAssertEqual(.eastSoutheast, Azimuth(101.25).cardinalDirection)
        XCTAssertEqual(.southeast, Azimuth(123.75).cardinalDirection)
        XCTAssertEqual(.southSoutheast, Azimuth(146.25).cardinalDirection)
        XCTAssertEqual(.south, Azimuth(168.75).cardinalDirection)
        XCTAssertEqual(.southSouthwest, Azimuth(191.25).cardinalDirection)
        XCTAssertEqual(.southwest, Azimuth(213.75).cardinalDirection)
        XCTAssertEqual(.westSouthwest, Azimuth(236.25).cardinalDirection)
        XCTAssertEqual(.west, Azimuth(258.75).cardinalDirection)
        XCTAssertEqual(.westNorthwest, Azimuth(281.25).cardinalDirection)
        XCTAssertEqual(.northwest, Azimuth(303.75).cardinalDirection)
        XCTAssertEqual(.northNorthwest, Azimuth(326.25).cardinalDirection)
    }

    func testCardinalDirectionPrecision() {
        XCTAssertEqual(.north, Azimuth(11.2499).cardinalDirection)
        XCTAssertEqual(.northNortheast, Azimuth(33.7499).cardinalDirection)
        XCTAssertEqual(.northeast, Azimuth(56.2499).cardinalDirection)
        XCTAssertEqual(.eastNortheast, Azimuth(78.7499).cardinalDirection)
        XCTAssertEqual(.east, Azimuth(101.2499).cardinalDirection)
        XCTAssertEqual(.eastSoutheast, Azimuth(123.7499).cardinalDirection)
        XCTAssertEqual(.southeast, Azimuth(146.2499).cardinalDirection)
        XCTAssertEqual(.southSoutheast, Azimuth(168.7499).cardinalDirection)
        XCTAssertEqual(.south, Azimuth(191.2499).cardinalDirection)
        XCTAssertEqual(.southSouthwest, Azimuth(213.7499).cardinalDirection)
        XCTAssertEqual(.southwest, Azimuth(236.2499).cardinalDirection)
        XCTAssertEqual(.westSouthwest, Azimuth(258.7499).cardinalDirection)
        XCTAssertEqual(.west, Azimuth(281.2499).cardinalDirection)
        XCTAssertEqual(.westNorthwest, Azimuth(303.7499).cardinalDirection)
        XCTAssertEqual(.northwest, Azimuth(326.2499).cardinalDirection)
        XCTAssertEqual(.northNorthwest, Azimuth(348.7499).cardinalDirection)
    }

    func testPlusOperator() {
        XCTAssertEqual(Azimuth(90.0), Azimuth(0.0) + 90.0)
        XCTAssertEqual(Azimuth(180.0), Azimuth(0.0) + 180.0)
        XCTAssertEqual(Azimuth(0.0), Azimuth(0.0) + 360.0)
        XCTAssertEqual(Azimuth(20.0), Azimuth(300.0) + 80.0)
        XCTAssertEqual(Azimuth(301.5), Azimuth(300.0) + 1.5)
    }

    func testMinusOperator() {
        XCTAssertEqual(Azimuth(270.0), Azimuth(0.0) - 90.0)
        XCTAssertEqual(Azimuth(180.0), Azimuth(0.0) - 180.0)
        XCTAssertEqual(Azimuth(0.0), Azimuth(0.0) - 360.0)
        XCTAssertEqual(Azimuth(220.0), Azimuth(300.0) - 80.0)
        XCTAssertEqual(Azimuth(298.5), Azimuth(300.0) - 1.5)
    }

    func testComparable() {
        XCTAssertTrue(Azimuth(180.0) < Azimuth(181.0))
        XCTAssertFalse(Azimuth(180.0) < Azimuth(179.0))
        XCTAssertFalse(Azimuth(180.0) < Azimuth(180.0))

        XCTAssertTrue(Azimuth(180.0) > Azimuth(179.0))
        XCTAssertFalse(Azimuth(180.0) > Azimuth(181.0))
        XCTAssertFalse(Azimuth(180.0) > Azimuth(180.0))

        XCTAssertTrue(Azimuth(180.0) <= Azimuth(181.0))
        XCTAssertFalse(Azimuth(180.0) <= Azimuth(179.0))
        XCTAssertTrue(Azimuth(180.0) <= Azimuth(180.0))

        XCTAssertTrue(Azimuth(180.0) >= Azimuth(179.0))
        XCTAssertFalse(Azimuth(180.0) >= Azimuth(181.0))
        XCTAssertTrue(Azimuth(180.0) >= Azimuth(180.0))

        XCTAssertNotEqual(Azimuth(180.0), Azimuth(179.0))
        XCTAssertNotEqual(Azimuth(180.0), Azimuth(181.0))
        XCTAssertEqual(Azimuth(180.0), Azimuth(180.0))
    }

    func testShortestDeltaAcrossZeroWrap() {
        XCTAssertEqual(10.0, Azimuth.shortestDelta(from: Azimuth(355.0), to: Azimuth(5.0)), accuracy: 0.001)
        XCTAssertEqual(-10.0, Azimuth.shortestDelta(from: Azimuth(5.0), to: Azimuth(355.0)), accuracy: 0.001)
        XCTAssertEqual(180.0, Azimuth.shortestDelta(from: Azimuth(0.0), to: Azimuth(180.0)), accuracy: 0.001)
    }
}

final class AppNightModeTests: XCTestCase {

    func testFollowSystemMapsToCorrectPreferenceValue() {
        XCTAssertEqual("follow_system", AppNightMode.followSystem.preferenceValue)
    }

    func testNoMapsToCorrectPreferenceValue() {
        XCTAssertEqual("no", AppNightMode.no.preferenceValue)
    }

    func testYesMapsToCorrectPreferenceValue() {
        XCTAssertEqual("yes", AppNightMode.yes.preferenceValue)
    }

    func testForPreferenceValueReturnsFollowSystem() {
        XCTAssertEqual(.followSystem, AppNightMode.forPreferenceValue("follow_system"))
    }

    func testForPreferenceValueReturnsNo() {
        XCTAssertEqual(.no, AppNightMode.forPreferenceValue("no"))
    }

    func testForPreferenceValueReturnsYes() {
        XCTAssertEqual(.yes, AppNightMode.forPreferenceValue("yes"))
    }

    func testForPreferenceValueFallsBackToFollowSystemForUnknownValue() {
        XCTAssertEqual(.followSystem, AppNightMode.forPreferenceValue("unknown"))
    }

    func testForPreferenceValueFallsBackToFollowSystemForEmptyValue() {
        XCTAssertEqual(.followSystem, AppNightMode.forPreferenceValue(""))
    }

    func testSensorAccuracyWarningFlags() {
        XCTAssertFalse(SensorAccuracy.unknown.isWarning)
        XCTAssertTrue(SensorAccuracy.noContact.isWarning)
        XCTAssertTrue(SensorAccuracy.unreliable.isWarning)
        XCTAssertTrue(SensorAccuracy.low.isWarning)
        XCTAssertTrue(SensorAccuracy.medium.isWarning)
        XCTAssertFalse(SensorAccuracy.high.isWarning)
    }

    func testAppErrorDialogFormatting() {
        let err = AppError.rotationVectorSensorFailed
        XCTAssertEqual("Sensor not available", err.message)
        XCTAssertTrue(err.formattedDialogMessage.contains("ROTATION_VECTOR_SENSOR_FAILED"))
        XCTAssertEqual("Location not available", AppError.locationDisabled.message)
    }
}
