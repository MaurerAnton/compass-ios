// SPDX-License-Identifier: GPL-3.0-only
// sensorDiagnostics.ts - Interference detection, compass accuracy scoring, bilinear declination cache, and heading stability metrics

import { declinationFor, totalFieldMicrotesla, type GeoLocation } from './wmm';

export interface FieldObservation {
  measuredMicrotesla: number;
  expectedMicrotesla: number;
  accuracy: string;
  tiltDegrees: number;
  reliable: boolean;
}

export type FieldHealth = 'unknown' | 'excellent' | 'fair' | 'interfered' | 'calibrating';

export interface FieldHealthReport {
  health: FieldHealth;
  relativeErrorPercent: number | null;
  deltaMicrotesla: number | null;
  recommendedAction: string;
}

/** Evaluates whether the measured magnetic field is plausible against the WMM-2020 expected norm. */
export function evaluateFieldHealth(obs: FieldObservation): FieldHealthReport {
  if (!Number.isFinite(obs.measuredMicrotesla) || obs.measuredMicrotesla <= 0) {
    return {
      health: 'unknown',
      relativeErrorPercent: null,
      deltaMicrotesla: null,
      recommendedAction: 'Move to obtain a magnetic reading.',
    };
  }
  if (!Number.isFinite(obs.expectedMicrotesla) || obs.expectedMicrotesla <= 0) {
    return {
      health: obs.accuracy === 'high' ? 'excellent' : 'fair',
      relativeErrorPercent: null,
      deltaMicrotesla: null,
      recommendedAction: 'Enable True North with location to compare against expected field.',
    };
  }
  const delta = obs.measuredMicrotesla - obs.expectedMicrotesla;
  const relErr = (Math.abs(delta) / obs.expectedMicrotesla) * 100.0;
  if (relErr > 60.0 || obs.accuracy === 'unreliable' || obs.accuracy === 'no_contact') {
    return {
      health: 'interfered',
      relativeErrorPercent: relErr,
      deltaMicrotesla: delta,
      recommendedAction: 'Strong magnetic interference detected. Move away from metal or magnets.',
    };
  }
  if (relErr > 25.0 || obs.accuracy !== 'high') {
    return {
      health: 'calibrating',
      relativeErrorPercent: relErr,
      deltaMicrotesla: delta,
      recommendedAction: 'Perform figure-eight calibration waves to improve accuracy.',
    };
  }
  if (relErr <= 10.0 && obs.reliable) {
    return {
      health: 'excellent',
      relativeErrorPercent: relErr,
      deltaMicrotesla: delta,
      recommendedAction: 'Compass field readings are consistent with the World Magnetic Model.',
    };
  }
  return {
    health: 'fair',
    relativeErrorPercent: relErr,
    deltaMicrotesla: delta,
    recommendedAction: 'Heading is usable; re-calibrate if accuracy drops.',
  };
}

/** 2D bilinear declination interpolator caching WMM evaluations over a bounding box. */
export class DeclinationGridCache {
  private readonly minLat: number;
  private readonly maxLat: number;
  private readonly minLon: number;
  private readonly maxLon: number;
  private readonly rows: number;
  private readonly cols: number;
  private readonly timestampMilliseconds: number;
  private readonly grid: number[][];

  constructor(
    minLat: number,
    maxLat: number,
    minLon: number,
    maxLon: number,
    rows = 4,
    cols = 4,
    timestampMilliseconds = Date.now(),
  ) {
    this.minLat = Math.min(minLat, maxLat);
    this.maxLat = Math.max(minLat, maxLat);
    this.minLon = Math.min(minLon, maxLon);
    this.maxLon = Math.max(minLon, maxLon);
    this.rows = Math.max(2, rows);
    this.cols = Math.max(2, cols);
    this.timestampMilliseconds = timestampMilliseconds;
    this.grid = [];
    for (let r = 0; r < this.rows; r++) {
      const lat = this.latAt(r / (this.rows - 1));
      const row: number[] = [];
      for (let c = 0; c < this.cols; c++) {
        const lon = this.lonAt(c / (this.cols - 1));
        row.push(
          declinationFor({
            latitude: lat,
            longitude: lon,
            altitude: 0,
            timestampMilliseconds,
          }),
        );
      }
      this.grid.push(row);
    }
  }

  private latAt(t: number): number {
    return this.minLat + t * (this.maxLat - this.minLat);
  }

  private lonAt(t: number): number {
    return this.minLon + t * (this.maxLon - this.minLon);
  }

  private clamp01(v: number): number {
    return Math.max(0, Math.min(1, v));
  }

  /** Interpolates declination in degrees at (latitude, longitude) using direction-preserving blend. */
  declinationAt(latitude: number, longitude: number): number {
    const u = this.clamp01((latitude - this.minLat) / Math.max(1e-6, this.maxLat - this.minLat));
    const v = this.clamp01((longitude - this.minLon) / Math.max(1e-6, this.maxLon - this.minLon));
    const fr = u * (this.rows - 1);
    const fc = v * (this.cols - 1);
    const r0 = Math.min(this.rows - 2, Math.floor(fr));
    const c0 = Math.min(this.cols - 2, Math.floor(fc));
    const tr = fr - r0;
    const tc = fc - c0;

    // Convert to unit vectors to avoid discontinuity near ±180° in high latitudes
    const sample = (deg: number): [number, number] => {
      const rad = (deg * Math.PI) / 180.0;
      return [Math.cos(rad), Math.sin(rad)];
    };
    const corners = [
      { w: (1 - tr) * (1 - tc), d: this.grid[r0][c0] },
      { w: (1 - tr) * tc, d: this.grid[r0][c0 + 1] },
      { w: tr * (1 - tc), d: this.grid[r0 + 1][c0] },
      { w: tr * tc, d: this.grid[r0 + 1][c0 + 1] },
    ];
    let sx = 0;
    let sy = 0;
    for (const { w, d } of corners) {
      const [x, y] = sample(d);
      sx += x * w;
      sy += y * w;
    }
    return (Math.atan2(sy, sx) * 180.0) / Math.PI;
  }

  get gridSize(): number {
    return this.rows * this.cols;
  }

  getTimestamp(): number {
    return this.timestampMilliseconds;
  }
}

/** Estimates angular jitter (standard deviation of short heading deltas) for smoothing tuning. */
export function headingJitterDegrees(samples: number[]): number {
  if (samples.length < 2) return 0;
  const deltas: number[] = [];
  for (let i = 1; i < samples.length; i++) {
    let d = ((samples[i] - samples[i - 1] + 540) % 360) - 180;
    deltas.push(d);
  }
  const mean = deltas.reduce((a, b) => a + b, 0) / deltas.length;
  const variance = deltas.reduce((acc, v) => acc + (v - mean) ** 2, 0) / deltas.length;
  return Math.sqrt(variance);
}

/** Computes multi-point WMM summary table along a route for compass testing & diagnostics. */
export interface RouteWmmPoint {
  name: string;
  latitude: number;
  longitude: number;
  declinationDeg: number;
  fieldMicrotesla: number;
}

export function sampleRouteWmm(
  points: { name: string; latitude: number; longitude: number }[],
  timestampMilliseconds = Date.now(),
): RouteWmmPoint[] {
  return points.map((p) => {
    const loc: GeoLocation = {
      latitude: p.latitude,
      longitude: p.longitude,
      altitude: 0,
      timestampMilliseconds,
    };
    return {
      name: p.name,
      latitude: p.latitude,
      longitude: p.longitude,
      declinationDeg: declinationFor(loc),
      fieldMicrotesla: totalFieldMicrotesla(loc),
    };
  });
}
