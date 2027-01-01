// SPDX-License-Identifier: GPL-3.0-only
// wmm.ts - Exact WMM-2020 spherical harmonic geomagnetic field model ported from CompassCore/Math/WorldMagneticModel.swift

export interface GeoLocation {
  latitude: number;
  longitude: number;
  altitude: number;
  timestampMilliseconds: number;
}

export interface GeomagneticResult {
  declination: number;
  inclination: number;
  northComponentNanoTesla: number;
  eastComponentNanoTesla: number;
  downComponentNanoTesla: number;
  horizontalIntensityNanoTesla: number;
  totalIntensityNanoTesla: number;
}

export const WMM_BASE_TIME_MS = 1_577_836_800_000; // 2020-01-01T00:00:00Z
export const WMM_MAX_ORDER = 12;

const EARTH_SEMI_MAJOR_KM = 6378.137;
const EARTH_SEMI_MINOR_KM = 6356.7523142;
const EARTH_REF_RADIUS_KM = 6371.2;

const G_COEFF: number[][] = [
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
];

const H_COEFF: number[][] = [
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
];

const DELTA_G: number[][] = [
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
];

const DELTA_H: number[][] = [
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
];

const SCHMIDT_QUASI_NORM: number[][] = (() => {
  const factors: number[][] = [[1.0]];
  for (let n = 1; n <= WMM_MAX_ORDER; n++) {
    const row = new Array<number>(n + 1).fill(0.0);
    row[0] = (factors[n - 1][0] * (2 * n - 1)) / n;
    for (let m = 1; m <= n; m++) {
      const mFactor = m === 1 ? 2.0 : 1.0;
      const ratio = ((n - m + 1) * mFactor) / (n + m);
      row[m] = row[m - 1] * Math.sqrt(ratio);
    }
    factors.push(row);
  }
  return factors;
})();

interface LegendreTable {
  p: number[][];
  pDeriv: number[][];
}

function buildLegendre(maxN: number, thetaRad: number): LegendreTable {
  const cosVal = Math.cos(thetaRad);
  const sinVal = Math.sin(thetaRad);
  const pTable: number[][] = [[1.0]];
  const dTable: number[][] = [[0.0]];

  for (let n = 1; n <= maxN; n++) {
    const pRow = new Array<number>(n + 1).fill(0.0);
    const dRow = new Array<number>(n + 1).fill(0.0);
    for (let m = 0; m <= n; m++) {
      if (n === m) {
        pRow[m] = sinVal * pTable[n - 1][m - 1];
        dRow[m] = cosVal * pTable[n - 1][m - 1] + sinVal * dTable[n - 1][m - 1];
      } else if (n === 1 || m === n - 1) {
        pRow[m] = cosVal * pTable[n - 1][m];
        dRow[m] = -sinVal * pTable[n - 1][m] + cosVal * dTable[n - 1][m];
      } else {
        const k = ((n - 1) * (n - 1) - m * m) / ((2 * n - 1) * (2 * n - 3));
        pRow[m] = cosVal * pTable[n - 1][m] - k * pTable[n - 2][m];
        dRow[m] =
          -sinVal * pTable[n - 1][m] + cosVal * dTable[n - 1][m] - k * dTable[n - 2][m];
      }
    }
    pTable.push(pRow);
    dTable.push(dRow);
  }
  return { p: pTable, pDeriv: dTable };
}

export function computeGeomagnetic(
  latitudeDegrees: number,
  longitudeDeg: number,
  altitudeMeters: number,
  timeMilliseconds: number,
): GeomagneticResult {
  const maxN = G_COEFF.length;
  const gdLatitudeDeg = Math.min(90.0 - 1e-5, Math.max(-90.0 + 1e-5, latitudeDegrees));
  const altitudeKm = altitudeMeters / 1000.0;
  const a2 = EARTH_SEMI_MAJOR_KM * EARTH_SEMI_MAJOR_KM;
  const b2 = EARTH_SEMI_MINOR_KM * EARTH_SEMI_MINOR_KM;
  const gdLatRad = (gdLatitudeDeg * Math.PI) / 180.0;
  const clat = Math.cos(gdLatRad);
  const slat = Math.sin(gdLatRad);
  const tlat = slat / clat;
  const latRad = Math.sqrt(a2 * clat * clat + b2 * slat * slat);

  const gcLatitudeRad = Math.atan(
    (tlat * (latRad * altitudeKm + b2)) / (latRad * altitudeKm + a2),
  );
  const gcLongitudeRad = (longitudeDeg * Math.PI) / 180.0;

  const radSq =
    altitudeKm * altitudeKm +
    2.0 * altitudeKm * Math.sqrt(a2 * clat * clat + b2 * slat * slat) +
    (a2 * a2 * clat * clat + b2 * b2 * slat * slat) / (a2 * clat * clat + b2 * slat * slat);
  const gcRadiusKm = Math.sqrt(radSq);

  const thetaRad = Math.PI / 2.0 - gcLatitudeRad;
  const legendre = buildLegendre(maxN - 1, thetaRad);

  const relativeRadiusPower = new Array<number>(maxN + 2).fill(1.0);
  relativeRadiusPower[1] = EARTH_REF_RADIUS_KM / gcRadiusKm;
  for (let index = 2; index < relativeRadiusPower.length; index++) {
    relativeRadiusPower[index] = relativeRadiusPower[index - 1] * relativeRadiusPower[1];
  }

  const sinMLon = new Array<number>(maxN).fill(0.0);
  const cosMLon = new Array<number>(maxN).fill(0.0);
  cosMLon[0] = 1.0;
  sinMLon[1] = Math.sin(gcLongitudeRad);
  cosMLon[1] = Math.cos(gcLongitudeRad);
  for (let m = 2; m < maxN; m++) {
    const x = m >> 1;
    sinMLon[m] = sinMLon[m - x] * cosMLon[x] + cosMLon[m - x] * sinMLon[x];
    cosMLon[m] = cosMLon[m - x] * cosMLon[x] - sinMLon[m - x] * sinMLon[x];
  }

  const inverseCosLatitude = 1.0 / Math.cos(gcLatitudeRad);
  const millisPerYear = 365.0 * 24.0 * 60.0 * 60.0 * 1000.0;
  const yearsSinceBase = (timeMilliseconds - WMM_BASE_TIME_MS) / millisPerYear;

  let gcX = 0.0;
  let gcY = 0.0;
  let gcZ = 0.0;

  for (let n = 1; n < maxN; n++) {
    for (let m = 0; m <= n; m++) {
      const g = G_COEFF[n][m] + yearsSinceBase * DELTA_G[n][m];
      const h = H_COEFF[n][m] + yearsSinceBase * DELTA_H[n][m];
      const normFactor = SCHMIDT_QUASI_NORM[n][m];
      const pnm = legendre.p[n][m];
      const dpnm = legendre.pDeriv[n][m];
      const relPow = relativeRadiusPower[n + 2];
      const gCosHsin = g * cosMLon[m] + h * sinMLon[m];

      gcX += relPow * gCosHsin * dpnm * normFactor;
      gcY += relPow * m * (g * sinMLon[m] - h * cosMLon[m]) * pnm * normFactor * inverseCosLatitude;
      gcZ -= (n + 1) * relPow * gCosHsin * pnm * normFactor;
    }
  }

  const latDiffRad = gdLatRad - gcLatitudeRad;
  const mX = gcX * Math.cos(latDiffRad) + gcZ * Math.sin(latDiffRad);
  const mY = gcY;
  const mZ = -gcX * Math.sin(latDiffRad) + gcZ * Math.cos(latDiffRad);

  const horizontal = Math.hypot(mX, mY);
  const total = Math.sqrt(mX * mX + mY * mY + mZ * mZ);
  const declination = (Math.atan2(mY, mX) * 180.0) / Math.PI;
  const inclination = (Math.atan2(mZ, horizontal) * 180.0) / Math.PI;

  return {
    declination,
    inclination,
    northComponentNanoTesla: mX,
    eastComponentNanoTesla: mY,
    downComponentNanoTesla: mZ,
    horizontalIntensityNanoTesla: horizontal,
    totalIntensityNanoTesla: total,
  };
}

export function declinationFor(location: GeoLocation): number {
  return computeGeomagnetic(
    location.latitude,
    location.longitude,
    location.altitude,
    location.timestampMilliseconds,
  ).declination;
}

export function totalFieldMicrotesla(location: GeoLocation): number {
  return (
    computeGeomagnetic(
      location.latitude,
      location.longitude,
      location.altitude,
      location.timestampMilliseconds,
    ).totalIntensityNanoTesla / 1000.0
  );
}
