// SPDX-License-Identifier: GPL-3.0-only
// compassHealth.ts - Compass session diagnostics, tilt guidance, heading stability score & declination drift tracking

import { Azimuth, type DisplayRotation } from './mathUtils';
import { CompassRegime } from './compassCalculator';
import { evaluateFieldHealth, type FieldHealth, type FieldHealthReport } from './sensorDiagnostics';

export interface CompassDiagnosticSnapshot {
  azimuthDegrees: number;
  sightingBearingDegrees: number;
  tiltDegrees: number;
  rollDegrees: number;
  regime: CompassRegime;
  reliable: boolean;
  accuracy: string;
  measuredFieldMicrotesla: number | null;
  expectedFieldMicrotesla: number | null;
  displayRotation: DisplayRotation;
  trueNorthEnabled: boolean;
  hasLocation: boolean;
  timestampMs: number;
}

export interface TiltGuidance {
  targetLabel: string;
  degreesToTarget: number;
  instruction: string;
}

/** Calculates actionable tilt guidance toward the active regime's ideal orientation. */
export function computeTiltGuidance(regime: CompassRegime, tiltDegrees: number): TiltGuidance {
  const clamped = Math.max(0, Math.min(180, tiltDegrees));
  if (regime === 'rose') {
    return {
      targetLabel: 'Flat Compass Rose',
      degreesToTarget: Math.round(clamped),
      instruction: 'Hold the phone flat to read the rotating compass rose.',
    };
  }
  if (regime === 'sighting') {
    const target = 90;
    return {
      targetLabel: 'Upright Sighting Mode',
      degreesToTarget: Math.round(Math.abs(clamped - target)),
      instruction: 'Hold the phone upright along your line of sight to aim.',
    };
  }
  return {
    targetLabel: 'Hold Level',
    degreesToTarget: Math.round(Math.abs(clamped - 90)),
    instruction: 'Tilt the screen upward away from the floor to resume reading.',
  };
}

export interface SessionQualityScore {
  score: number; // 0..100
  grade: 'excellent' | 'good' | 'fair' | 'poor';
  fieldHealth: FieldHealth;
  factors: string[];
  report: FieldHealthReport;
}

/** Computes a 0..100 heading confidence score combining reliability, accuracy, field health, and tilt. */
export function computeSessionQualityScore(snapshot: CompassDiagnosticSnapshot): SessionQualityScore {
  const factors: string[] = [];
  let score = 0;

  if (snapshot.reliable) {
    score += 35;
    factors.push('Active axis horizontal component >= 0.30');
  } else {
    factors.push('Heading axis near vertical (unreliable)');
  }

  if (snapshot.accuracy === 'high') {
    score += 30;
    factors.push('Sensor accuracy high');
  } else if (snapshot.accuracy === 'medium') {
    score += 18;
    factors.push('Sensor accuracy medium');
  } else if (snapshot.accuracy === 'low') {
    score += 8;
    factors.push('Sensor accuracy low — calibrate');
  } else {
    factors.push('Sensor accuracy unavailable or unreliable');
  }

  const report = evaluateFieldHealth({
    measuredMicrotesla: snapshot.measuredFieldMicrotesla ?? 0,
    expectedMicrotesla: snapshot.expectedFieldMicrotesla ?? 0,
    accuracy: snapshot.accuracy,
    tiltDegrees: snapshot.tiltDegrees,
    reliable: snapshot.reliable,
  });

  if (report.health === 'excellent') {
    score += 25;
    factors.push('Magnetic field consistent with WMM');
  } else if (report.health === 'fair') {
    score += 16;
    factors.push('Magnetic field within normal tolerance');
  } else if (report.health === 'calibrating') {
    score += 8;
    factors.push('Frequency / calibration recommended');
  } else if (report.health === 'interfered') {
    factors.push('Magnetic interference detected');
  } else {
    score += 10;
    factors.push('Reference field not evaluated');
  }

  if (snapshot.regime === 'hint') {
    factors.push('Display locked in hold-level hint regime');
  } else if (snapshot.tiltDegrees <= 160) {
    score += 10;
  }

  const clamped = Math.max(0, Math.min(100, Math.round(score)));
  const grade: SessionQualityScore['grade'] =
    clamped >= 85 ? 'excellent' : clamped >= 68 ? 'good' : clamped >= 45 ? 'fair' : 'poor';
  return { score: clamped, grade, fieldHealth: report.health, factors, report };
}

export interface DeclinationDriftPoint {
  timestampMs: number;
  ageYears: number;
  declinationDeg: number;
  totalFieldMicrotesla: number;
}

export interface DeclinationDriftSummary {
  points: DeclinationDriftPoint[];
  driftDegPerYear: number;
  driftMicroteslaPerYear: number;
  minDeclinationDeg: number;
  maxDeclinationDeg: number;
}

/** Evaluates WMM declination and total field evolution over a multi-year span. */
export function sampleDeclinationDrift(
  latitude: number,
  longitude: number,
  altitude: number,
  startYear: number,
  endYear: number,
  stepYears = 1,
  evalFn: (lat: number, lon: number, alt: number, tsMs: number) => { declination: number; totalMicrotesla: number },
): DeclinationDriftSummary {
  const points: DeclinationDriftPoint[] = [];
  const step = Math.max(0.25, stepYears);
  const startMs = Date.UTC(startYear, 0, 1);
  const endMs = Date.UTC(endYear, 0, 1);
  for (let t = startMs; t <= endMs + 1; t += step * 365.25 * 86_400_000) {
    const res = evalFn(latitude, longitude, altitude, t);
    points.push({
      timestampMs: t,
      ageYears: (t - startMs) / (365.25 * 86_400_000),
      declinationDeg: res.declination,
      totalFieldMicrotesla: res.totalMicrotesla,
    });
  }
  const first = points[0];
  const last = points[points.length - 1];
  const spanYears = Math.max(0.25, (last.timestampMs - first.timestampMs) / (365.25 * 86_400_000));
  const decs = points.map((p) => p.declinationDeg);
  return {
    points,
    driftDegPerYear: (last.declinationDeg - first.declinationDeg) / spanYears,
    driftMicroteslaPerYear: (last.totalFieldMicrotesla - first.totalFieldMicrotesla) / spanYears,
    minDeclinationDeg: Math.min(...decs),
    maxDeclinationDeg: Math.max(...decs),
  };
}

export function formatCompassDiagnosticLine(snapshot: CompassDiagnosticSnapshot): string {
  const az = new Azimuth(snapshot.azimuthDegrees);
  const axis = snapshot.trueNorthEnabled ? 'True North' : 'Magnetic North';
  const loc = snapshot.hasLocation ? 'GPS' : 'No GPS';
  return `${String(az.roundedDegrees).padStart(3, '0')}° ${az.cardinalDirection} · tilt ${Math.round(snapshot.tiltDegrees)}° · ${snapshot.accuracy} · ${axis} (${loc}) · rot ${snapshot.displayRotation}°`;
}

export function formatFieldDelta(measured: number | null, expected: number | null): string {
  if (measured === null || expected === null) return 'N/A';
  const delta = measured - expected;
  const sign = delta >= 0 ? '+' : '';
  return `${sign}${delta.toFixed(1)} µT (${((Math.abs(delta) / Math.max(1, expected)) * 100).toFixed(1)}%)`;
}

export function describeRegime(regime: CompassRegime): string {
  switch (regime) {
    case CompassRegime.Rose:
      return 'Compass Rose';
    case CompassRegime.Sighting:
      return 'Sighting Strip';
    case CompassRegime.Hint:
      return 'Hold Level Hint';
  }
}

export function angleDeltaSigned(fromDeg: number, toDeg: number): number {
  let delta = (((toDeg - fromDeg) % 360) + 360) % 360;
  if (delta > 180) delta -= 360;
  return delta;
}

export function compass_NormalizeRange(deg: number): number {
  return ((deg % 360) + 360) % 360;
}
