// SPDX-License-Identifier: GPL-3.0-only
// compassGeometry.ts - Compass rose, sighting strip, calibration diagram & vector math ported from CompassCore/Math & CompassApp/Views

import { Azimuth, cardinalShortLabel, normalizeAngle } from './mathUtils';

export interface CompassRoseMetrics {
  canvasSize: number;
  centerX: number;
  centerY: number;
  outerRadius: number;
  labelRadius: number;
  cardinalRadius: number;
  needleLength: number;
  needleWidth: number;
  tickMajorLength: number;
  tickMinorLength: number;
}

export function computeCompassRoseMetrics(canvasSize: number): CompassRoseMetrics {
  const half = canvasSize / 2.0;
  const outer = canvasSize * 0.36;
  return {
    canvasSize,
    centerX: half,
    centerY: half,
    outerRadius: outer,
    labelRadius: canvasSize * 0.46,
    cardinalRadius: outer * 0.82,
    needleLength: outer * 0.88,
    needleWidth: outer * 0.11,
    tickMajorLength: canvasSize * 0.042,
    tickMinorLength: canvasSize * 0.022,
  };
}

export interface Point2D {
  x: number;
  y: number;
}

export function polarPoint(centerX: number, centerY: number, radius: number, angleDeg: number): Point2D {
  const rad = (angleDeg * Math.PI) / 180.0;
  return {
    x: centerX + radius * Math.sin(rad),
    y: centerY - radius * Math.cos(rad),
  };
}

export interface TickMarkSpec {
  degrees: number;
  inner: Point2D;
  outer: Point2D;
  isMajor: boolean;
  isRedNorth: boolean;
}

export function buildRoseTicks(metrics: CompassRoseMetrics, azimuthDegrees: number): TickMarkSpec[] {
  const ticks: TickMarkSpec[] = [];
  const drawnAz = normalizeAngle(azimuthDegrees);
  for (let deg = 0; deg < 360; deg += 2) {
    const isMajor = deg % 30 === 0 || deg % 10 === 0;
    const tickLen = deg % 30 === 0 ? metrics.tickMajorLength : isMajor ? metrics.tickMinorLength * 1.35 : metrics.tickMinorLength;
    const rendered = deg - drawnAz;
    const inner = polarPoint(metrics.centerX, metrics.centerY, metrics.outerRadius, rendered);
    const outer = polarPoint(metrics.centerX, metrics.centerY, metrics.outerRadius + tickLen, rendered);
    ticks.push({
      degrees: deg,
      inner,
      outer,
      isMajor,
      isRedNorth: deg === 0,
    });
  }
  return ticks;
}

export interface RoseLabelSpec {
  degrees: number;
  text: string;
  x: number;
  y: number;
  isRedNorth: boolean;
  isCardinal: boolean;
}

export function buildRoseLabels(metrics: CompassRoseMetrics, azimuthDegrees: number): RoseLabelSpec[] {
  const drawnAz = normalizeAngle(azimuthDegrees);
  const labels: RoseLabelSpec[] = [];
  for (let deg = 0; deg < 360; deg += 30) {
    const rendered = deg - drawnAz;
    const pos = polarPoint(metrics.centerX, metrics.centerY, metrics.labelRadius, rendered);
    labels.push({
      degrees: deg,
      text: String(deg),
      x: pos.x,
      y: pos.y,
      isRedNorth: deg === 0,
      isCardinal: false,
    });
  }
  for (const [deg, text] of [
    [0, 'N'],
    [90, 'E'],
    [180, 'S'],
    [270, 'W'],
  ] as [number, string][]) {
    const rendered = deg - drawnAz;
    const pos = polarPoint(metrics.centerX, metrics.centerY, metrics.cardinalRadius, rendered);
    labels.push({
      degrees: deg,
      text,
      x: pos.x,
      y: pos.y,
      isRedNorth: deg === 0,
      isCardinal: true,
    });
  }
  return labels;
}

export interface StripGeometry {
  width: number;
  height: number;
  pixelsPerDegree: number;
  visibleSpanDegrees: number;
}

export function computeStripGeometry(width: number, height: number, pitchDegrees = 4.0): StripGeometry {
  const pixelsPerDegree = Math.max(2.0, width / 72.0);
  return {
    width,
    height,
    pixelsPerDegree,
    visibleSpanDegrees: (width / pixelsPerDegree) * pitchDegrees,
  };
}

/** Computes x coordinate on the sighting compass strip for a given mark relative to bearing. */
export function stripXForDegree(
  markDegrees: number,
  bearingDegrees: number,
  width: number,
  pitchDegrees = 4.0,
): number {
  let delta = normalizeAngle(markDegrees - bearingDegrees);
  if (delta > 180) delta -= 360;
  const pPD = Math.max(2.0, width / 72.0);
  return width / 2.0 + (delta / pitchDegrees) * pPD;
}

export interface CalibrationVectorSegment {
  start: Point2D;
  end: Point2D;
  label: string;
}

/** Figure-eight infinity calibration path points for sensor accuracy dialog diagram. */
export function buildFigureEightPath(cx: number, cy: number, scaleX: number, scaleY: number, samples = 64): Point2D[] {
  const pts: Point2D[] = [];
  for (let i = 0; i <= samples; i++) {
    const t = (i / samples) * 2.0 * Math.PI;
    const x = cx + scaleX * Math.sin(t);
    const y = cy + scaleY * Math.sin(2.0 * t) * 0.5;
    pts.push({ x, y });
  }
  return pts;
}

export interface MagneticVectorOverlay {
  dialAngleDeg: number;
  arrowLengthFactor: number;
  formattedField: string;
}

/** Computes dial vector rotation matching CompassVectorDisplayView. */
export function magneticVectorOverlay(
  bearingDeg: number,
  tiltDeg: number,
  fieldMicrotesla: number | null,
): MagneticVectorOverlay {
  const clampedTilt = Math.max(0, Math.min(180, tiltDeg));
  const arrowLengthFactor = Math.max(0.2, Math.min(1.0, 1.0 - clampedTilt / 180.0));
  const formattedField =
    fieldMicrotesla === null ? '' : `${Math.round(fieldMicrotesla)}\u00A0µT`;
  return {
    dialAngleDeg: normalizeAngle(bearingDeg),
    arrowLengthFactor,
    formattedField,
  };
}

export function formatAzimuthSummary(az: Azimuth): string {
  return `${az.roundedDegrees}° ${cardinalShortLabel(az.cardinalDirection)}`;
}

export function formatRoseDegreeLabel(deg: number): string {
  return `${Math.round(normalizeAngle(deg))}°`;
}

export { normalizeAngle };
