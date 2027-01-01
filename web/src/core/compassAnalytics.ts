// SPDX-License-Identifier: GPL-3.0-only
// compassAnalytics.ts - Coordinate conversion (geodetic/ECEF/ENU), magnetic bearing utilities, and WMM grid computations

import { GeoLocation } from './wmm';

export interface Vec3 {
  x: number;
  y: number;
  z: number;
}

export const WGS84_A = 6378137.0;
export const WGS84_F = 1.0 / 298.257223563;
export const WGS84_E2 = WGS84_F * (2.0 - WGS84_F);

export function geodeticToEcef(location: GeoLocation): Vec3 {
  const lat = (location.latitude * Math.PI) / 180.0;
  const lon = (location.longitude * Math.PI) / 180.0;
  const sinLat = Math.sin(lat);
  const cosLat = Math.cos(lat);
  const N = WGS84_A / Math.sqrt(1.0 - WGS84_E2 * sinLat * sinLat);
  const x = (N + location.altitude) * cosLat * Math.cos(lon);
  const y = (N + location.altitude) * cosLat * Math.sin(lon);
  const z = (N * (1.0 - WGS84_E2) + location.altitude) * sinLat;
  return { x, y, z };
}

export function ecefToGeodetic(pt: Vec3): { lat: number; lon: number; alt: number } {
  const lon = Math.atan2(pt.y, pt.x);
  const p = Math.hypot(pt.x, pt.y);
  let lat = Math.atan2(pt.z, p * (1.0 - WGS84_E2));
  let alt = 0;
  for (let i = 0; i < 4; i++) {
    const sinLat = Math.sin(lat);
    const N = WGS84_A / Math.sqrt(1.0 - WGS84_E2 * sinLat * sinLat);
    alt = p / Math.max(1e-9, Math.cos(lat)) - N;
    lat = Math.atan2(pt.z, p * (1.0 - (WGS84_E2 * N) / (N + alt)));
  }
  return {
    lat: (lat * 180.0) / Math.PI,
    lon: (lon * 180.0) / Math.PI,
    alt,
  };
}

/** Converts local North/East/Down magnetic field components (nT) to total field and dip. */
export function nedToFieldMetrics(north: number, east: number, down: number): {
  horizontal: number;
  total: number;
  declinationDeg: number;
  inclinationDeg: number;
} {
  const horizontal = Math.hypot(north, east);
  const total = Math.sqrt(north * north + east * east + down * down);
  return {
    horizontal,
    total,
    declinationDeg: (Math.atan2(east, north) * 180.0) / Math.PI,
    inclinationDeg: (Math.atan2(down, horizontal) * 180.0) / Math.PI,
  };
}

/** Great-circle haversine distance in kilometers between two GPS coordinates. */
export function haversineDistanceKm(a: GeoLocation, b: GeoLocation): number {
  const R = 6371.0;
  const dLat = ((b.latitude - a.latitude) * Math.PI) / 180.0;
  const dLon = ((b.longitude - a.longitude) * Math.PI) / 180.0;
  const lat1 = (a.latitude * Math.PI) / 180.0;
  const lat2 = (b.latitude * Math.PI) / 180.0;
  const h =
    Math.sin(dLat / 2) ** 2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.min(1.0, Math.sqrt(h)));
}

/** Computes initial great-circle bearing from point `a` to `b` in degrees clockwise from true north. */
export function initialBearingDeg(a: GeoLocation, b: GeoLocation): number {
  const lat1 = (a.latitude * Math.PI) / 180.0;
  const lat2 = (b.latitude * Math.PI) / 180.0;
  const dLon = ((b.longitude - a.longitude) * Math.PI) / 180.0;
  const y = Math.sin(dLon) * Math.cos(lat2);
  const x =
    Math.cos(lat1) * Math.sin(lat2) - Math.sin(lat1) * Math.cos(lat2) * Math.cos(dLon);
  return (((Math.atan2(y, x) * 180.0) / Math.PI) % 360.0 + 360.0) % 360.0;
}

export interface HeadingSample {
  heading: number;
  timestampMs: number;
}

export interface HeadingSmootherStats {
  smoothed: number;
  rateDegPerSec: number;
  spanDeg: number;
}

/** Circular exponential moving average over unit vectors handles 359° -> 1° wrap-around gracefully. */
export class CircularHeadingSmoother {
  private alpha: number;
  private vx = 1.0;
  private vy = 0.0;
  private initialized = false;
  private lastTimestamp = 0;
  private lastHeading = 0;

  constructor(alpha = 0.3) {
    this.alpha = Math.max(0.01, Math.min(1.0, alpha));
  }

  reset(): void {
    this.vx = 1.0;
    this.vy = 0.0;
    this.initialized = false;
    this.lastTimestamp = 0;
    this.lastHeading = 0;
  }

  push(degrees: number, timestampMs = Date.now()): HeadingSmootherStats {
    const rad = (degrees * Math.PI) / 180.0;
    const cx = Math.cos(rad);
    const cy = Math.sin(rad);
    if (!this.initialized) {
      this.vx = cx;
      this.vy = cy;
      this.initialized = true;
    } else {
      this.vx = this.vx * (1.0 - this.alpha) + cx * this.alpha;
      this.vy = this.vy * (1.0 - this.alpha) + cy * this.alpha;
    }
    const smoothed = (((Math.atan2(this.vy, this.vx) * 180.0) / Math.PI) % 360.0 + 360.0) % 360.0;
    let dt = 0;
    if (this.lastTimestamp > 0 && timestampMs > this.lastTimestamp) {
      dt = (timestampMs - this.lastTimestamp) / 1000.0;
    }
    let delta = ((degrees - this.lastHeading + 540.0) % 360.0) - 180.0;
    const rateDegPerSec = dt > 0 ? delta / dt : 0;
    this.lastTimestamp = timestampMs;
    this.lastHeading = degrees;
    delta = Math.abs(delta);
    return { smoothed, rateDegPerSec, spanDeg: delta };
  }
}

export interface SunPosition {
  azimuthDeg: number;
  elevationDeg: number;
}

/** Computes approximate solar azimuth/elevation for daylight calibration reference. */
export function approximateSunPosition(
  location: GeoLocation,
  date = new Date(location.timestampMilliseconds),
): SunPosition {
  const dayOfYear = Math.floor(
    (date.getTime() - Date.UTC(date.getUTCFullYear(), 0, 0)) / 86_400_000,
  );
  const declinationDeg = 23.44 * Math.sin(((360 / 365) * (284 + dayOfYear) * Math.PI) / 180);
  const hourUtc = date.getUTCHours() + date.getUTCMinutes() / 60 + date.getUTCSeconds() / 3600;
  const solarTimeHours = hourUtc + location.longitude / 15.0;
  const hourAngle = (solarTimeHours - 12.0) * 15.0;
  const latRad = (location.latitude * Math.PI) / 180;
  const decRad = (declinationDeg * Math.PI) / 180;
  const haRad = (hourAngle * Math.PI) / 180;

  const sinElev = Math.max(
    -1,
    Math.min(
      1,
      Math.sin(latRad) * Math.sin(decRad) +
        Math.cos(latRad) * Math.cos(decRad) * Math.cos(haRad),
    ),
  );
  const elevationDeg = (Math.asin(sinElev) * 180) / Math.PI;
  const azRad = Math.atan2(
    -Math.sin(haRad),
    Math.tan(decRad) * Math.cos(latRad) - Math.sin(latRad) * Math.cos(haRad),
  );
  const azimuthDeg = (((azRad * 180) / Math.PI) + 180 + 360) % 360;
  return { azimuthDeg, elevationDeg };
}
