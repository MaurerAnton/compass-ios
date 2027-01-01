// SPDX-License-Identifier: GPL-3.0-only
// compassPresets.ts - World city WMM reference presets, bearing formats, and compass rose UI helpers

import { GeoLocation, declinationFor, totalFieldMicrotesla } from './wmm';
import { Azimuth, cardinalShortLabel } from './mathUtils';

export interface CityCompassPreset {
  id: string;
  name: string;
  latitude: number;
  longitude: number;
  altitude: number;
}

export const CITY_COMPASS_PRESETS: CityCompassPreset[] = [
  { id: 'berlin', name: 'Berlin', latitude: 52.52, longitude: 13.405, altitude: 34 },
  { id: 'london', name: 'London', latitude: 51.5074, longitude: -0.1278, altitude: 11 },
  { id: 'new_york', name: 'New York', latitude: 40.7128, longitude: -74.006, altitude: 10 },
  { id: 'tokyo', name: 'Tokyo', latitude: 35.6762, longitude: 139.6503, altitude: 40 },
  { id: 'sydney', name: 'Sydney', latitude: -33.8688, longitude: 151.2093, altitude: 58 },
  { id: 'quito', name: 'Quito', latitude: -0.1807, longitude: -78.4678, altitude: 2850 },
  { id: 'reykjavik', name: 'Reykjavik', latitude: 64.1466, longitude: -21.9426, altitude: 15 },
  { id: 'capetown', name: 'Cape Town', latitude: -33.9249, longitude: 18.4241, altitude: 25 },
  { id: 'saopaulo', name: 'Sao Paulo', latitude: -23.5505, longitude: -46.6333, altitude: 760 },
  { id: 'moscow', name: 'Moscow', latitude: 55.7558, longitude: 37.6173, altitude: 156 },
  { id: 'singapore', name: 'Singapore', latitude: 1.3521, longitude: 103.8198, altitude: 15 },
  { id: 'anchorage', name: 'Anchorage', latitude: 61.2181, longitude: -149.9003, altitude: 31 },
];

export interface CityCompassInfo {
  preset: CityCompassPreset;
  declinationDeg: number;
  totalFieldMicrotesla: number;
  makesTrueNorthWest: boolean;
  summary: string;
}

export function cityCompassInfo(
  preset: CityCompassPreset,
  timestampMilliseconds = Date.now(),
): CityCompassInfo {
  const loc: GeoLocation = {
    latitude: preset.latitude,
    longitude: preset.longitude,
    altitude: preset.altitude,
    timestampMilliseconds,
  };
  const dec = declinationFor(loc);
  const total = totalFieldMicrotesla(loc);
  const direction = dec >= 0 ? 'East' : 'West';
  return {
    preset,
    declinationDeg: dec,
    totalFieldMicrotesla: total,
    makesTrueNorthWest: dec > 0,
    summary: `${preset.name}: ${Math.abs(dec).toFixed(1)}° ${direction}, ${total.toFixed(1)} µT`,
  };
}

export function allCityCompassInfos(timestampMilliseconds = Date.now()): CityCompassInfo[] {
  return CITY_COMPASS_PRESETS.map((p) => cityCompassInfo(p, timestampMilliseconds));
}

export type BearingFormat = 'degrees' | 'quadrant' | 'mils';

/** Formats a bearing in degrees, quadrant bearing (N 45° E), or NATO mils (6400 mils = 360°). */
export function formatBearing(bearingDegrees: number, format: BearingFormat): string {
  const az = new Azimuth(bearingDegrees);
  if (format === 'degrees') {
    return `${String(az.roundedDegrees).padStart(3, '0')}° ${cardinalShortLabel(az.cardinalDirection)}`;
  }
  if (format === 'mils') {
    const mils = Math.round((az.degrees / 360.0) * 6400) % 6400;
    return `${String(mils).padStart(4, '0')} mil`;
  }
  const d = az.degrees;
  let prefix: string;
  let suffix: string;
  let angle: number;
  if (d >= 0 && d < 90) {
    prefix = 'N';
    suffix = 'E';
    angle = d;
  } else if (d >= 90 && d < 180) {
    prefix = 'S';
    suffix = 'E';
    angle = 180 - d;
  } else if (d >= 180 && d < 270) {
    prefix = 'S';
    suffix = 'W';
    angle = d - 180;
  } else {
    prefix = 'N';
    suffix = 'W';
    angle = 360 - d;
  }
  return `${prefix} ${Math.round(angle)}° ${suffix}`;
}

export interface CardinalAbbreviationGuide {
  short: string;
  full: string;
  degrees: number;
}

export const CARDINAL_ABBREVIATIONS: CardinalAbbreviationGuide[] = [
  { short: 'N', full: 'North', degrees: 0 },
  { short: 'E', full: 'East', degrees: 90 },
  { short: 'S', full: 'South', degrees: 180 },
  { short: 'W', full: 'West', degrees: 270 },
];

export const INTERCARDINAL_ABBREVIATIONS: CardinalAbbreviationGuide[] = [
  { short: 'NE', full: 'Northeast', degrees: 45 },
  { short: 'SE', full: 'Southeast', degrees: 135 },
  { short: 'SW', full: 'Southwest', degrees: 225 },
  { short: 'NW', full: 'Northwest', degrees: 315 },
];

export interface DialColorTokens {
  face: string;
  ring: string;
  tickMajor: string;
  tickMinor: string;
  needleNorth: string;
  needleSouth: string;
  hub: string;
}

export const MATERIAL3_TEAL_LIGHT: DialColorTokens = {
  face: '#F3EDF7',
  ring: '#006A6A',
  tickMajor: '#1C1B1F',
  tickMinor: '#625B71',
  needleNorth: '#BA1A1A',
  needleSouth: '#006A6A',
  hub: '#FFFBFE',
};

export const MATERIAL3_TEAL_DARK: DialColorTokens = {
  face: '#1A1F1F',
  ring: '#4DD0E1',
  tickMajor: '#E0E3E2',
  tickMinor: '#BFC9C8',
  needleNorth: '#FFB4AB',
  needleSouth: '#4DD0E1',
  hub: '#101414',
};

export interface CompassCalibrationChecklistItem {
  id: string;
  title: string;
  detail: string;
}

export const CALIBRATION_CHECKLIST: CompassCalibrationChecklistItem[] = [
  {
    id: 'away_metal',
    title: 'Avoid magnetic interference',
    detail: 'Keep away from speakers, magnets, car dashboards, and metal desks.',
  },
  {
    id: 'figure_eight',
    title: 'Wave in a figure-eight',
    detail: 'Tilt the phone and trace several figure-eight loops along all three axes.',
  },
  {
    id: 'remove_case',
    title: 'Remove magnetic cases or accessories',
    detail: 'Magnets or MagSafe wallets can distort heading readings.',
  },
  {
    id: 'sighting_hold',
    title: 'Hold upright to aim',
    detail: 'Tilt the phone upright to aim a sighting line at a distant landmark.',
  },
];

export function declinationAdjustmentDescription(declinationDeg: number): string {
  const abs = Math.abs(declinationDeg).toFixed(1);
  if (Math.abs(declinationDeg) < 0.2) {
    return 'Magnetic North and True North closely align here.';
  }
  return declinationDeg > 0
    ? `Magnetic North lies ${abs}° East of True North.`
    : `Magnetic North lies ${abs}° West of True North.`;
}
