// SPDX-License-Identifier: GPL-3.0-only
// compassCalculator.ts - Regime hysteresis & CompassReading calculator ported from CompassCore/Math/CompassReadingCalculator.swift

import { Azimuth } from './mathUtils';

export enum CompassRegime {
  Rose = 'rose',
  Sighting = 'sighting',
  Hint = 'hint',
}

export interface CompassReading {
  azimuth: Azimuth;
  sightingBearing: Azimuth;
  tilt: number;
  roll: number;
  regime: CompassRegime;
  reliable: boolean;
}

export const ROSE_TO_SIGHTING_ENTER_DEGREES = 70.0;
export const SIGHTING_TO_ROSE_EXIT_DEGREES = 52.0;
export const SIGHTING_TO_HINT_ENTER_DEGREES = 130.0;
export const HINT_TO_SIGHTING_EXIT_DEGREES = 110.0;
const RELIABLE_MIN_HORIZONTAL_COMPONENT = 0.3;

export function initialReading(): CompassReading {
  return {
    azimuth: new Azimuth(0),
    sightingBearing: new Azimuth(180),
    tilt: 0,
    roll: 0,
    regime: CompassRegime.Rose,
    reliable: true,
  };
}

export function nextRegimeWithoutSighting(previous: CompassRegime, tilt: number): CompassRegime {
  if (previous === CompassRegime.Hint) {
    return tilt < SIGHTING_TO_ROSE_EXIT_DEGREES ? CompassRegime.Rose : CompassRegime.Hint;
  }
  return tilt > SIGHTING_TO_HINT_ENTER_DEGREES ? CompassRegime.Hint : CompassRegime.Rose;
}

export function nextRegime(
  previous: CompassRegime,
  tilt: number,
  sightingModeEnabled: boolean,
): CompassRegime {
  if (!sightingModeEnabled) {
    return nextRegimeWithoutSighting(previous, tilt);
  }
  if (previous === CompassRegime.Rose) {
    if (tilt > SIGHTING_TO_HINT_ENTER_DEGREES) return CompassRegime.Hint;
    if (tilt > ROSE_TO_SIGHTING_ENTER_DEGREES) return CompassRegime.Sighting;
    return CompassRegime.Rose;
  }
  if (previous === CompassRegime.Sighting) {
    if (tilt > SIGHTING_TO_HINT_ENTER_DEGREES) return CompassRegime.Hint;
    if (tilt < SIGHTING_TO_ROSE_EXIT_DEGREES) return CompassRegime.Rose;
    return CompassRegime.Sighting;
  }
  // Hint
  if (tilt < SIGHTING_TO_ROSE_EXIT_DEGREES) return CompassRegime.Rose;
  if (tilt < HINT_TO_SIGHTING_EXIT_DEGREES) return CompassRegime.Sighting;
  return CompassRegime.Hint;
}

export function nextCompassReading(
  previous: CompassReading,
  r: number[],
  declinationDegrees: number,
  sightingModeEnabled = true,
): CompassReading {
  if (r.length !== 9) {
    throw new Error(`Invalid rotation matrix size: ${r.length}`);
  }
  const toDeg = (rad: number): number => (rad * 180.0) / Math.PI;
  const azimuthDegrees = toDeg(Math.atan2(r[1], r[4]));
  const sightingBearingDegrees = toDeg(Math.atan2(-r[2], -r[5]));
  const rollDegrees = toDeg(Math.atan2(-r[6], r[8]));
  const clampedR8 = Math.max(-1.0, Math.min(1.0, r[8]));
  const tiltDegrees = toDeg(Math.acos(clampedR8));

  const regime = nextRegime(previous.regime, tiltDegrees, sightingModeEnabled);

  let horizontalComponent = 0.0;
  if (regime === CompassRegime.Rose) horizontalComponent = Math.hypot(r[1], r[4]);
  else if (regime === CompassRegime.Sighting) horizontalComponent = Math.hypot(r[2], r[5]);

  const reliable =
    regime !== CompassRegime.Hint && horizontalComponent >= RELIABLE_MIN_HORIZONTAL_COMPONENT;

  return {
    azimuth: new Azimuth(azimuthDegrees + declinationDegrees),
    sightingBearing: new Azimuth(sightingBearingDegrees + declinationDegrees),
    tilt: tiltDegrees,
    roll: rollDegrees,
    regime,
    reliable,
  };
}
