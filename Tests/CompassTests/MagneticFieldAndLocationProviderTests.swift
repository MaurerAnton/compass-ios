// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - MagneticFieldStrengthFilterTest.kt & LocationProviderSelectorTest.kt

import XCTest
@testable import CompassCore

final class MagneticFieldStrengthFilterTests: XCTestCase {
    private let delta: Float = 0.001

    func testFirstSamplePassesThroughAsMagnitude() {
        XCTAssertEqual(50.0, MagneticFieldStrengthFilter.next(previous: nil, x: 30, y: 40, z: 0), accuracy: delta)
        XCTAssertEqual(50.0, MagneticFieldStrengthFilter.next(previous: nil, x: 0, y: -30, z: -40), accuracy: delta)
    }

    func testSteadyInputStaysSteady() {
        XCTAssertEqual(50.0, MagneticFieldStrengthFilter.next(previous: 50, x: 30, y: 40, z: 0), accuracy: delta)
    }

    func testStepMovesBySmoothingFactorPerSample() {
        let next = MagneticFieldStrengthFilter.next(previous: 50, x: 0, y: 0, z: 90)
        XCTAssertEqual(50.0 + MagneticFieldStrengthFilter.smoothingFactor * 40.0, next, accuracy: delta)
    }

    func testStepSettlesWithinAboutASecondAtFiveHertz() {
        var strength: Float? = 50.0
        for _ in 0..<10 {
            strength = MagneticFieldStrengthFilter.next(previous: strength, x: 0, y: 0, z: 90)
        }
        XCTAssertEqual(90.0, strength ?? 0, accuracy: 40.0 * 0.1)
    }
}

final class LocationProviderSelectorTests: XCTestCase {
    private let passiveProvider = "passive"
    private let sdkR = 30
    private let sdkS = 31
    private let sdk37 = 37

    private let allProviders = ["passive", "fused", "gps", "network"]

    private func select(
        sdkInt: Int,
        fine: Bool,
        coarse: Bool,
        enabled: [String]? = nil
    ) -> Set<String> {
        Set(LocationProviderSelector.select(
            sdkInt: sdkInt,
            fineGranted: fine,
            coarseGranted: coarse,
            enabledProviders: enabled ?? allProviders
        ))
    }

    func testNoPermissionSelectsNothing() {
        XCTAssertEqual(Set<String>(), select(sdkInt: sdk37, fine: false, coarse: false))
        XCTAssertEqual(Set<String>(), select(sdkInt: sdkR, fine: false, coarse: false))
    }

    func testCoarseFromAndroid12SelectsFusedGpsAndNetwork() {
        let expected: Set<String> = ["fused", "gps", "network"]
        XCTAssertEqual(expected, select(sdkInt: sdkS, fine: false, coarse: true))
        XCTAssertEqual(expected, select(sdkInt: sdk37, fine: false, coarse: true))
    }

    func testCoarseFromAndroid12WithoutNetworkProviderStillSelectsGps() {
        let expected: Set<String> = ["fused", "gps"]
        XCTAssertEqual(
            expected,
            select(sdkInt: sdk37, fine: false, coarse: true, enabled: ["passive", "fused", "gps"])
        )
    }

    func testFineBeforeAndroid12SelectsGpsAndNetworkButNotFused() {
        XCTAssertEqual(Set(["gps", "network"]), select(sdkInt: sdkR, fine: true, coarse: true))
    }

    func testCoarseOnlyBeforeAndroid12SelectsNetworkOnly() {
        XCTAssertEqual(Set(["network"]), select(sdkInt: sdkR, fine: false, coarse: true))
    }

    func testOnlyEnabledProvidersAreSelected() {
        XCTAssertEqual(Set(["gps"]), select(sdkInt: sdkR, fine: true, coarse: true, enabled: ["gps"]))
        XCTAssertEqual(Set<String>(), select(sdkInt: sdkR, fine: false, coarse: true, enabled: ["gps"]))
    }

    func testPassiveAndUnknownProvidersAreNeverSelected() {
        XCTAssertEqual(
            Set<String>(),
            select(sdkInt: sdk37, fine: true, coarse: true, enabled: ["passive", "custom"])
        )
    }
}
