// SPDX-License-Identifier: GPL-3.0-only
// compassSensorBridge.ts - Browser DeviceOrientation + Geolocation bridge & simulation driver

import { remapRotationMatrix, type DisplayRotation, type RotationVector } from './mathUtils';
import { SensorAccuracy, type CompassViewModel } from './compassSettings';

export interface OrientationSample {
  alpha: number | null;
  beta: number | null;
  gamma: number | null;
  webkitCompassHeading?: number | null;
}

/** Converts W3C DeviceOrientation Euler angles (ZXY intrinsic) into an ENU rotation vector for CompassViewModel. */
export function orientationToRotationVector(sample: OrientationSample): RotationVector | null {
  const alphaRad = ((sample.alpha ?? 0) * Math.PI) / 180.0;
  const betaRad = ((sample.beta ?? 0) * Math.PI) / 180.0;
  const gammaRad = ((sample.gamma ?? 0) * Math.PI) / 180.0;

  // Compose quaternion q = qz(alpha) * qx(beta) * qy(gamma)
  const ca = Math.cos(alphaRad / 2);
  const sa = Math.sin(alphaRad / 2);
  const cb = Math.cos(betaRad / 2);
  const sb = Math.sin(betaRad / 2);
  const cg = Math.cos(gammaRad / 2);
  const sg = Math.sin(gammaRad / 2);

  // qx * qy
  const qx1 = cb * sg;
  const qy1 = sb * cg;
  const qz1 = -sb * sg;
  const qw1 = cb * cg;

  // qz(alpha) * (qx*qy)
  const qz = ca * qz1 + sa * qw1;
  const qx = ca * qx1 + sa * qy1;
  const qy = ca * qy1 - sa * qx1;

  // Handle iOS webkitCompassHeading directly when provided
  if (typeof sample.webkitCompassHeading === 'number' && Number.isFinite(sample.webkitCompassHeading)) {
    const h = (sample.webkitCompassHeading * Math.PI) / 180.0;
    return {
      x: -Math.sin(h / 2),
      y: Math.cos(h / 2) * Math.sin(betaRad / 2),
      z: -Math.cos(betaRad / 2) * Math.sin(h / 2),
    };
  }

  return { x: qx, y: qy, z: qz };
}

export function screenOrientationToDisplayRotation(angleDeg: number): DisplayRotation {
  const norm = ((Math.round(angleDeg / 90) * 90) % 360 + 360) % 360;
  if (norm === 90) return 90;
  if (norm === 180) return 180;
  if (norm === 270) return 270;
  return 0;
}

export class BrowserCompassSensorBridge {
  private readonly vm: CompassViewModel;
  private listeningOrientation = false;
  private watchingLocation: number | null = null;
  private lastOrientationAt = 0;
  private orientationHandler: ((ev: DeviceOrientationEvent) => void) | null = null;

  constructor(vm: CompassViewModel) {
    this.vm = vm;
  }

  async start(): Promise<boolean> {
    if (typeof window === 'undefined' || !('DeviceOrientationEvent' in window)) {
      return false;
    }
    const ctor = window.DeviceOrientationEvent as unknown as {
      requestPermission?: () => Promise<'granted' | 'denied'>;
    };
    if (typeof ctor.requestPermission === 'function') {
      try {
        const state = await ctor.requestPermission();
        if (state !== 'granted') return false;
      } catch {
        return false;
      }
    }

    if (this.listeningOrientation) return true;
    this.orientationHandler = (ev: DeviceOrientationEvent) => {
      const now = Date.now();
      if (now - this.lastOrientationAt < 60) return; // ~16 Hz throttling
      this.lastOrientationAt = now;
      const vec = orientationToRotationVector({
        alpha: ev.alpha,
        beta: ev.beta,
        gamma: ev.gamma,
        webkitCompassHeading:
          (ev as DeviceOrientationEvent & { webkitCompassHeading?: number }).webkitCompassHeading ??
          null,
      });
      if (!vec) return;
      const rot = screenOrientationToDisplayRotation(
        typeof screen !== 'undefined' && screen.orientation
          ? screen.orientation.angle
          : typeof window.orientation === 'number'
            ? window.orientation
            : 0,
      );
      this.vm.setRotationVector(vec, rot);
      // Derive approximate magnetic field magnitude from device orientation when magnetometer delta isn't exposed
      const mag = 25 + 25 * Math.abs(Math.cos(((ev.beta ?? 0) * Math.PI) / 180));
      this.vm.setMagneticField(mag, 0, 12);
      this.vm.setSensorAccuracy(SensorAccuracy.Medium);
    };
    window.addEventListener('deviceorientation', this.orientationHandler, true);
    this.listeningOrientation = true;
    return true;
  }

  requestLocationRefresh(): void {
    if (typeof navigator === 'undefined' || !navigator.geolocation) {
      this.vm.setLocationStatus('not_present');
      return;
    }
    this.vm.setLocationStatus('loading');
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        this.vm.setLocation({
          latitude: pos.coords.latitude,
          longitude: pos.coords.longitude,
          altitude: pos.coords.altitude ?? 0,
          timestampMilliseconds: pos.timestamp || Date.now(),
        });
      },
      () => {
        this.vm.setLocationStatus('permission_denied');
      },
      { enableHighAccuracy: false, timeout: 10000, maximumAge: 60000 },
    );
  }

  stop(): void {
    if (this.orientationHandler && typeof window !== 'undefined') {
      window.removeEventListener('deviceorientation', this.orientationHandler, true);
      this.orientationHandler = null;
    }
    this.listeningOrientation = false;
    if (this.watchingLocation !== null && typeof navigator !== 'undefined' && navigator.geolocation) {
      navigator.geolocation.clearWatch(this.watchingLocation);
      this.watchingLocation = null;
    }
  }
}

export { remapRotationMatrix, SensorAccuracy, type DisplayRotation, type RotationVector };
