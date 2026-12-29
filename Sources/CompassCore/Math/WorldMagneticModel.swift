// SPDX-License-Identifier: GPL-3.0-only
// World Magnetic Model implementation matching Android GeomagneticField semantics (WMM-2020).

import Foundation

/// Spherical-harmonic geomagnetic field calculator based on the World Magnetic Model
/// (matching AOSP `android.hardware.GeomagneticField` WMM-2020 implementation).
public struct WorldMagneticModel: Sendable {
    /// Reference date for WMM-2020 secular variation: January 1, 2020 00:00:00 UTC.
    public static let baseTimeMilliseconds: Int64 = 1_577_836_800_000

    public static let maxOrder = 12

    private static let earthSemiMajorAxisKm: Float = 6378.137
    private static let earthSemiMinorAxisKm: Float = 6356.7523142
    private static let earthReferenceRadiusKm: Float = 6371.2

    // WMM-2020 Gauss coefficients (nT and nT/year) for degree n = 1...12, order m = 0...n.
    private static let gCoeff: [[Float]] = [
        [0.0],
        [-29404.5, -1450.7],
        [-2500.0, 2982.0, 1676.8],
        [1363.9, -2381.0, 1236.2, 525.7],
        [903.1, 809.4, 86.2, -309.4, 47.9],
        [-234.4, 363.1, 187.8, -140.7, -151.2, 13.7],
        [65.9, 65.6, 73.0, -121.5, -36.2, 13.5, -64.7],
        [80.6, -76.8, -8.3, 56.5, 15.8, 6.4, -7.2, 9.8],
        [23.6, 9.8, -17.5, -0.4, -21.1, 15.3, 13.7, -16.5, -0.3],
        [5.0, 8.2, 2.9, -1.4, -1.1, -13.3, 1.1, 8.9, -9.3, -11.9],
        [-1.9, -6.2, -0.1, 1.7, -0.9, 0.6, -0.9, 1.9, 1.4, -2.4, -3.9],
        [3.0, -1.4, -2.5, 2.4, -0.9, 0.3, -0.7, -0.1, 1.4, -0.6, 0.2, 3.1],
        [-2.0, -0.1, 0.5, 1.3, -1.2, 0.7, 0.3, 0.5, -0.2, -0.5, 0.1, -1.1, -0.3],
    ]

    private static let hCoeff: [[Float]] = [
        [0.0],
        [0.0, 4652.9],
        [0.0, -2991.6, -734.8],
        [0.0, -82.2, 241.8, -542.9],
        [0.0, 282.0, -158.4, 199.8, -350.1],
        [0.0, 47.7, 208.4, -121.3, 32.2, 99.1],
        [0.0, -19.1, 25.0, 52.7, -64.4, 9.0, 68.1],
        [0.0, -51.4, -16.8, 2.3, 23.5, -2.2, -27.2, -1.9],
        [0.0, 8.4, -15.3, 12.8, -11.8, 14.9, 3.6, -6.9, 2.8],
        [0.0, -23.3, 11.1, 9.8, -5.1, -6.2, 7.8, 0.4, -1.5, 9.7],
        [0.0, 3.4, -0.2, 3.5, 4.8, -8.6, -0.1, -4.2, -3.4, -0.1, -8.8],
        [0.0, 0.0, 2.6, -0.5, -0.4, 0.6, -0.2, -1.7, -1.6, -3.0, -2.0, -2.6],
        [0.0, -1.2, 0.5, 1.3, -1.8, 0.1, 0.7, -0.1, 0.6, 0.2, -0.9, 0.0, 0.5],
    ]

    private static let deltaG: [[Float]] = [
        [0.0],
        [6.7, 7.7],
        [-11.5, -7.1, -2.2],
        [2.8, -6.2, 3.4, -12.2],
        [-1.1, -1.6, -6.0, 5.4, -5.5],
        [-0.3, 0.6, -0.7, 0.1, 1.2, 1.0],
        [-0.6, -0.4, 0.5, 1.4, -1.4, 0.0, 0.8],
        [-0.1, -0.3, -0.1, 0.7, 0.2, -0.5, -0.8, 1.0],
        [-0.1, 0.1, -0.1, 0.5, -0.1, 0.4, 0.5, 0.0, 0.4],
        [-0.1, -0.2, 0.0, 0.4, -0.3, 0.0, 0.3, 0.0, 0.0, -0.4],
        [0.0, 0.0, 0.0, 0.2, -0.1, -0.2, 0.0, -0.1, -0.2, -0.1, 0.0],
        [0.0, -0.1, 0.0, 0.0, 0.0, -0.1, 0.0, 0.0, -0.1, -0.1, -0.1, -0.1],
        [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.1],
    ]

    private static let deltaH: [[Float]] = [
        [0.0],
        [0.0, -25.1],
        [0.0, -30.2, -23.9],
        [0.0, 5.7, -1.0, 1.1],
        [0.0, 0.2, 6.9, 3.7, -5.6],
        [0.0, 0.1, 2.5, -0.9, 3.0, 0.5],
        [0.0, 0.1, -1.8, -1.4, 0.9, 0.1, 1.0],
        [0.0, 0.5, 0.6, -0.7, -0.2, -1.2, 0.2, 0.3],
        [0.0, -0.3, 0.7, -0.2, 0.5, -0.3, -0.5, 0.4, 0.1],
        [0.0, -0.3, 0.2, -0.4, 0.4, 0.1, 0.0, -0.2, 0.5, 0.2],
        [0.0, 0.0, 0.1, -0.3, 0.1, -0.2, 0.1, 0.0, -0.1, 0.2, 0.0],
        [0.0, 0.0, 0.1, 0.0, 0.2, 0.0, 0.0, 0.1, 0.0, -0.1, 0.0, 0.0],
        [0.0, 0.0, 0.0, -0.1, 0.1, 0.0, 0.0, 0.0, 0.1, 0.0, 0.0, 0.0, -0.1],
    ]

    /// Ratio between Gauss-normalized and Schmidt quasi-normalized associated Legendre functions.
    private static let schmidtQuasiNormFactors: [[Float]] = {
        var factors: [[Float]] = [[1.0]]
        for n in 1..<maxOrder {
            var row = [Float](repeating: 0.0, count: n + 1)
            row[0] = factors[n - 1][0] * Float(2 * n - 1) / Float(n)
            for m in 1...n {
                let mFactor: Float = (m == 1) ? 2.0 : 1.0
                let ratio = Float((n - m + 1)) * mFactor / Float(n + m)
                row[m] = row[m - 1] * sqrt(ratio)
            }
            factors.append(row)
        }
        return factors
    }()

    /// Computes magnetic declination in degrees (east positive) for the given location.
    public static func declination(for location: GeoLocation) -> Float {
        compute(for: location).declination
    }

    /// Computes expected total magnetic field strength in microteslas (µT) for the given location.
    public static func totalFieldMicrotesla(for location: GeoLocation) -> Float {
        compute(for: location).totalIntensityNanoTesla / 1000.0
    }

    /// Computes geomagnetic field components in the local geodetic frame at `location`.
    public static func compute(for location: GeoLocation) -> GeomagneticResult {
        compute(
            latitudeDegrees: Float(location.latitude),
            longitudeDegrees: Float(location.longitude),
            altitudeMeters: Float(location.altitude),
            timeMilliseconds: location.timestampMilliseconds
        )
    }

    /// Computes geomagnetic field components using the exact AOSP `GeomagneticField` formulation.
    public static func compute(
        latitudeDegrees rawLatitude: Float,
        longitudeDegrees longitudeDeg: Float,
        altitudeMeters: Float,
        timeMilliseconds: Int64
    ) -> GeomagneticResult {
        let maxN = gCoeff.count

        // Clamp extreme poles to avoid singularities, matching AOSP GeomagneticField.
        let gdLatitudeDeg = min(90.0 - 1e-5, max(-90.0 + 1e-5, rawLatitude))
        let altitudeKm = altitudeMeters / 1000.0
        let a2 = earthSemiMajorAxisKm * earthSemiMajorAxisKm
        let b2 = earthSemiMinorAxisKm * earthSemiMinorAxisKm
        let gdLatRad = Double(gdLatitudeDeg) * .pi / 180.0
        let clat = Float(cos(gdLatRad))
        let slat = Float(sin(gdLatRad))
        let tlat = slat / clat
        let latRad = sqrt(a2 * clat * clat + b2 * slat * slat)

        let gcLatitudeRad = atan(tlat * (latRad * altitudeKm + b2) / (latRad * altitudeKm + a2))
        let gcLongitudeRad = longitudeDeg * .pi / 180.0

        let radSq = altitudeKm * altitudeKm
            + 2.0 * altitudeKm * sqrt(a2 * clat * clat + b2 * slat * slat)
            + (a2 * a2 * clat * clat + b2 * b2 * slat * slat) / (a2 * clat * clat + b2 * slat * slat)
        let gcRadiusKm = sqrt(radSq)

        // Associated Legendre table for cos(theta) where theta = pi/2 - geocentricLatitude
        let thetaRad = Float.pi / 2.0 - gcLatitudeRad
        let legendre = LegendreTable(maxN: maxN - 1, thetaRad: thetaRad)

        // Compute (referenceRadius / radius)^n for n = 0...maxN+1
        var relativeRadiusPower = [Float](repeating: 1.0, count: maxN + 2)
        relativeRadiusPower[1] = earthReferenceRadiusKm / gcRadiusKm
        for index in 2..<relativeRadiusPower.count {
            relativeRadiusPower[index] = relativeRadiusPower[index - 1] * relativeRadiusPower[1]
        }

        // Recurrence tables for sin(m * lon) and cos(m * lon)
        var sinMLon = [Float](repeating: 0.0, count: maxN)
        var cosMLon = [Float](repeating: 0.0, count: maxN)
        cosMLon[0] = 1.0
        sinMLon[1] = Float(sin(gcLongitudeRad))
        cosMLon[1] = Float(cos(gcLongitudeRad))
        for m in 2..<maxN {
            let x = m >> 1
            sinMLon[m] = sinMLon[m - x] * cosMLon[x] + cosMLon[m - x] * sinMLon[x]
            cosMLon[m] = cosMLon[m - x] * cosMLon[x] - sinMLon[m - x] * sinMLon[x]
        }

        let inverseCosLatitude = 1.0 / Float(cos(gcLatitudeRad))
        let millisecondsPerYear: Float = 365.0 * 24.0 * 60.0 * 60.0 * 1000.0
        let yearsSinceBase = Float(Double(timeMilliseconds - baseTimeMilliseconds)) / millisecondsPerYear

        var gcX: Float = 0.0
        var gcY: Float = 0.0
        var gcZ: Float = 0.0

        for n in 1..<maxN {
            for m in 0...n {
                let g = gCoeff[n][m] + yearsSinceBase * deltaG[n][m]
                let h = hCoeff[n][m] + yearsSinceBase * deltaH[n][m]
                let normFactor = schmidtQuasiNormFactors[n][m]
                let pnm = legendre.p[n][m]
                let dpnm = legendre.pDeriv[n][m]

                gcX += relativeRadiusPower[n + 2]
                    * (g * cosMLon[m] + h * sinMLon[m])
                    * dpnm
                    * normFactor

                gcY += relativeRadiusPower[n + 2]
                    * Float(m)
                    * (g * sinMLon[m] - h * cosMLon[m])
                    * pnm
                    * normFactor
                    * inverseCosLatitude

                gcZ -= Float(n + 1) * relativeRadiusPower[n + 2]
                    * (g * cosMLon[m] + h * sinMLon[m])
                    * pnm
                    * normFactor
            }
        }

        let latDiffRad = gdLatRad - Double(gcLatitudeRad)
        let mX = gcX * Float(cos(latDiffRad)) + gcZ * Float(sin(latDiffRad))
        let mY = gcY
        let mZ = -gcX * Float(sin(latDiffRad)) + gcZ * Float(cos(latDiffRad))

        let horizontal = hypot(mX, mY)
        let total = sqrt(mX * mX + mY * mY + mZ * mZ)
        let declination = Float(Double(atan2(mY, mX)) * 180.0 / .pi)
        let inclination = Float(Double(atan2(mZ, horizontal)) * 180.0 / .pi)

        return GeomagneticResult(
            declination: declination,
            inclination: inclination,
            northComponentNanoTesla: mX,
            eastComponentNanoTesla: mY,
            downComponentNanoTesla: mZ,
            horizontalIntensityNanoTesla: horizontal,
            totalIntensityNanoTesla: total
        )
    }

    /// Gauss-normalized associated Legendre functions `P_n^m(cos theta)` and their derivatives.
    private struct LegendreTable {
        let p: [[Float]]
        let pDeriv: [[Float]]

        init(maxN: Int, thetaRad: Float) {
            let cosVal = cos(thetaRad)
            let sinVal = sin(thetaRad)

            var pTable: [[Float]] = [[1.0]]
            var dTable: [[Float]] = [[0.0]]

            for n in 1...maxN {
                var pRow = [Float](repeating: 0.0, count: n + 1)
                var dRow = [Float](repeating: 0.0, count: n + 1)
                for m in 0...n {
                    if n == m {
                        pRow[m] = sinVal * pTable[n - 1][m - 1]
                        dRow[m] = cosVal * pTable[n - 1][m - 1] + sinVal * dTable[n - 1][m - 1]
                    } else if n == 1 || m == n - 1 {
                        pRow[m] = cosVal * pTable[n - 1][m]
                        dRow[m] = -sinVal * pTable[n - 1][m] + cosVal * dTable[n - 1][m]
                    } else {
                        let k = Float((n - 1) * (n - 1) - m * m) / Float((2 * n - 1) * (2 * n - 3))
                        pRow[m] = cosVal * pTable[n - 1][m] - k * pTable[n - 2][m]
                        dRow[m] = -sinVal * pTable[n - 1][m] + cosVal * dTable[n - 1][m] - k * dTable[n - 2][m]
                    }
                }
                pTable.append(pRow)
                dTable.append(dRow)
            }

            self.p = pTable
            self.pDeriv = dTable
        }
    }
}

/// Computed geomagnetic field vector components in the local geodetic frame (nT).
public struct GeomagneticResult: Equatable, Sendable {
    /// Magnetic declination in degrees (east positive).
    public let declination: Float
    /// Magnetic inclination (dip) in degrees (down positive).
    public let inclination: Float
    /// Northward component in nanotesla.
    public let northComponentNanoTesla: Float
    /// Eastward component in nanotesla.
    public let eastComponentNanoTesla: Float
    /// Downward component in nanotesla.
    public let downComponentNanoTesla: Float
    /// Horizontal field intensity in nanotesla.
    public let horizontalIntensityNanoTesla: Float
    /// Total field intensity in nanotesla.
    public let totalIntensityNanoTesla: Float
}
