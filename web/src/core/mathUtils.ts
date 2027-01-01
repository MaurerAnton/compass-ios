// SPDX-License-Identifier: GPL-3.0-only
// mathUtils.ts - Azimuth, CardinalDirection, MathUtils, MagneticFieldStrengthFilter, CompassHapticTracker ported from CompassCore/Math/*.swift

import { GeoLocation, declinationFor, totalFieldMicrotesla } from './wmm';

export enum CardinalDirection {
  North = 'North',
  NNE = 'North-northeast',
  NE = 'Northeast',
  ENE = 'East-northeast',
  East = 'East',
  ESE = 'East-southeast',
  SE = 'Southeast',
  SSE = 'South-southeast',
  South = 'South',
  SSW = 'South-southwest',
  SW = 'Southwest',
  WSW = 'West-southwest',
  West = 'West',
  WNW = 'West-northwest',
  NW = 'Northwest',
  NNW = 'North-northwest',
}

export function cardinalShortLabel(d: CardinalDirection): string {
  switch (d) {
    case CardinalDirection.North:
      return 'N';
    case CardinalDirection.NNE:
      return 'NNE';
    case CardinalDirection.NE:
      return 'NE';
    case CardinalDirection.ENE:
      return 'ENE';
    case CardinalDirection.East:
      return 'E';
    case CardinalDirection.ESE:
      return 'ESE';
    case CardinalDirection.SE:
      return 'SE';
    case CardinalDirection.SSE:
      return 'SSE';
    case CardinalDirection.South:
      return 'S';
    case CardinalDirection.SSW:
      return 'SSW';
    case CardinalDirection.SW:
      return 'SW';
    case CardinalDirection.WSW:
      return 'WSW';
    case CardinalDirection.West:
      return 'W';
    case CardinalDirection.WNW:
      return 'WNW';
    case CardinalDirection.NW:
      return 'NW';
    case CardinalDirection.NNW:
      return 'NNW';
  }
}

export function normalizeAngle(angleInDegrees: number): number {
  const shifted = angleInDegrees + 360.0;
  let result = shifted % 360.0;
  if (result < 0) result += 360.0;
  if (result >= 360.0) result = result % 360.0;
  return result;
}

export function cardinalDirectionFor(normalizedDegrees: number): CardinalDirection {
  const d = normalizeAngle(normalizedDegrees);
  if (d >= 11.25 && d < 33.75) return CardinalDirection.NNE;
  if (d >= 33.75 && d < 56.25) return CardinalDirection.NE;
  if (d >= 56.25 && d < 78.75) return CardinalDirection.ENE;
  if (d >= 78.75 && d < 101.25) return CardinalDirection.East;
  if (d >= 101.25 && d < 123.75) return CardinalDirection.ESE;
  if (d >= 123.75 && d < 146.25) return CardinalDirection.SE;
  if (d >= 146.25 && d < 168.75) return CardinalDirection.SSE;
  if (d >= 168.75 && d < 191.25) return CardinalDirection.South;
  if (d >= 191.25 && d < 213.75) return CardinalDirection.SSW;
  if (d >= 213.75 && d < 236.25) return CardinalDirection.SW;
  if (d >= 236.25 && d < 258.75) return CardinalDirection.WSW;
  if (d >= 258.75 && d < 281.25) return CardinalDirection.West;
  if (d >= 281.25 && d < 303.75) return CardinalDirection.WNW;
  if (d >= 303.75 && d < 326.25) return CardinalDirection.NW;
  if (d >= 326.25 && d < 348.75) return CardinalDirection.NNW;
  return CardinalDirection.North;
}

export class Azimuth {
  readonly degrees: number;
  readonly roundedDegrees: number;
  readonly cardinalDirection: CardinalDirection;

  constructor(rawDegrees: number) {
    if (!Number.isFinite(rawDegrees)) {
      throw new Error(`Degrees must be finite but was '${rawDegrees}'`);
    }
    this.degrees = normalizeAngle(rawDegrees);
    const rounded = Math.round(rawDegrees);
    this.roundedDegrees = Math.round(normalizeAngle(rounded)) % 360;
    this.cardinalDirection = cardinalDirectionFor(this.degrees);
  }

  add(otherDegrees: number): Azimuth {
    return new Azimuth(this.degrees + otherDegrees);
  }

  subtract(otherDegrees: number): Azimuth {
    return new Azimuth(this.degrees - otherDegrees);
  }

  static shortestDelta(from: Azimuth, to: Azimuth): number {
    let delta = (to.degrees - from.degrees) % 360.0;
    if (delta > 180.0) delta -= 360.0;
    if (delta < -180.0) delta += 360.0;
    return delta;
  }
}

export type DisplayRotation = 0 | 90 | 180 | 270;

export interface RotationVector {
  x: number;
  y: number;
  z: number;
}

export function rotationMatrixFromVector(v: RotationVector): number[] {
  const q1 = v.x;
  const q2 = v.y;
  const q3 = v.z;
  const q0Sq = Math.max(0.0, 1.0 - q1 * q1 - q2 * q2 - q3 * q3);
  const q0 = Math.sqrt(q0Sq);
  const sqQ1 = 2.0 * q1 * q1;
  const sqQ2 = 2.0 * q2 * q2;
  const sqQ3 = 2.0 * q3 * q3;
  const q1q2 = 2.0 * q1 * q2;
  const q3q0 = 2.0 * q3 * q0;
  const q1q3 = 2.0 * q1 * q3;
  const q2q0 = 2.0 * q2 * q0;
  const q2q3 = 2.0 * q2 * q3;
  const q1q0 = 2.0 * q1 * q0;

  return [
    1.0 - sqQ2 - sqQ3,
    q1q2 - q3q0,
    q1q3 + q2q0,
    q1q2 + q3q0,
    1.0 - sqQ1 - sqQ3,
    q2q3 - q1q0,
    q1q3 - q2q0,
    q2q3 + q1q0,
    1.0 - sqQ1 - sqQ2,
  ];
}

function remapAxes(matrix: number[], newX: number, newY: number): number[] {
  const out = new Array<number>(9).fill(0.0);
  const xCol = Math.abs(newX) - 1;
  const xSign = newX < 0 ? -1.0 : 1.0;
  const yCol = Math.abs(newY) - 1;
  const ySign = newY < 0 ? -1.0 : 1.0;
  const zCol = 3 - xCol - yCol;
  for (let col = 0; col < 3; col++) {
    out[col] = matrix[xCol * 3 + col] * xSign;
    out[3 + col] = matrix[yCol * 3 + col] * ySign;
    out[6 + col] = matrix[zCol * 3 + col];
  }
  return out;
}

export function remapRotationMatrix(matrix: number[], displayRotation: DisplayRotation): number[] {
  switch (displayRotation) {
    case 0:
      return remapAxes(matrix, 1, 2);
    case 90:
      return remapAxes(matrix, 2, -1);
    case 180:
      return remapAxes(matrix, -1, -2);
    case 270:
      return remapAxes(matrix, -2, 1);
  }
}

export function remappedRotationMatrix(
  vector: RotationVector,
  displayRotation: DisplayRotation,
): number[] {
  return remapRotationMatrix(rotationMatrixFromVector(vector), displayRotation);
}

export function closestNumberFromInterval(number: number, interval: number): number {
  if (interval === 0) return 0;
  return Math.round(number / interval) * interval;
}

export function isAzimuthBetweenTwoPoints(
  azimuth: Azimuth,
  pointA: Azimuth,
  pointB: Azimuth,
): boolean {
  const aToB = (pointB.degrees - pointA.degrees + 360.0) % 360.0;
  const aToAz = (azimuth.degrees - pointA.degrees + 360.0) % 360.0;
  return aToB <= 180.0 !== aToAz > aToB;
}

export function formatMagneticFieldStrength(microtesla: number): string {
  return `${Math.round(microtesla)}\u00A0µT`;
}

export class MagneticFieldStrengthFilter {
  static readonly smoothingFactor = 0.25;
  private previous: number | null = null;

  next(x: number, y: number, z: number): number {
    const magnitude = Math.sqrt(x * x + y * y + z * z);
    if (this.previous === null) {
      this.previous = magnitude;
      return magnitude;
    }
    this.previous =
      this.previous + MagneticFieldStrengthFilter.smoothingFactor * (magnitude - this.previous);
    return this.previous;
  }

  reset(): void {
    this.previous = null;
  }
}

export class CompassHapticTracker {
  static readonly feedbackIntervalDegrees = 2.0;
  private lastFeedbackPoint: Azimuth | null = null;
  private enabled = false;

  update(enabled: boolean, bearing: Azimuth): boolean {
    if (!enabled) {
      this.enabled = false;
      this.lastFeedbackPoint = null;
      return false;
    }
    const lastWasEnabled = this.enabled;
    this.enabled = true;
    if (!lastWasEnabled || !this.lastFeedbackPoint) {
      this.lastFeedbackPoint = CompassHapticTracker.closestMark(bearing);
      return false;
    }
    const inside = isAzimuthBetweenTwoPoints(
      bearing,
      this.lastFeedbackPoint.subtract(CompassHapticTracker.feedbackIntervalDegrees),
      this.lastFeedbackPoint.add(CompassHapticTracker.feedbackIntervalDegrees),
    );
    if (!inside) {
      this.lastFeedbackPoint = CompassHapticTracker.closestMark(bearing);
      return true;
    }
    return false;
  }

  reset(): void {
    this.enabled = false;
    this.lastFeedbackPoint = null;
  }

  static closestMark(bearing: Azimuth): Azimuth {
    return new Azimuth(
      closestNumberFromInterval(bearing.degrees, CompassHapticTracker.feedbackIntervalDegrees),
    );
  }
}

export { declinationFor, totalFieldMicrotesla, type GeoLocation };
