// SPDX-License-Identifier: GPL-3.0-only
// compassSettings.ts - Settings repository & CompassViewModel ported from CompassCore/Settings/*.swift & CompassViewModel.swift

import {
  CompassHapticTracker,
  GeoLocation,
  MagneticFieldStrengthFilter,
  remappedRotationMatrix,
  type DisplayRotation,
  type RotationVector,
} from './mathUtils';
import { declinationFor, totalFieldMicrotesla } from './wmm';
import {
  CompassReading,
  CompassRegime,
  initialReading,
  nextCompassReading,
} from './compassCalculator';

export enum SensorAccuracy {
  Unknown = 'unknown',
  NoContact = 'no_contact',
  Unreliable = 'unreliable',
  Low = 'low',
  Medium = 'medium',
  High = 'high',
}

export function isAccuracyWarning(acc: SensorAccuracy): boolean {
  return acc !== SensorAccuracy.Unknown && acc !== SensorAccuracy.High;
}

export type LocationStatus = 'not_present' | 'loading' | 'present' | 'permission_denied';

export interface CompassPreferences {
  trueNorth: boolean;
  hapticFeedback: boolean;
  screenOrientationLocked: boolean;
  sightingMode: boolean;
  autoShowSensorStatusDialogEnabled: boolean;
  showMagneticFieldStrength: boolean;
  nightMode: 'follow_system' | 'light' | 'dark';
}

export const PREF_KEYS = {
  trueNorth: 'pref_true_north',
  hapticFeedback: 'pref_haptic_feedback',
  screenOrientationLocked: 'pref_screen_orientation_locked',
  sightingMode: 'pref_sighting_mode',
  autoShowSensorStatusDialogEnabled: 'pref_auto_show_sensor_status_dialog',
  showMagneticFieldStrength: 'pref_show_magnetic_field_strength',
  nightMode: 'pref_night_mode',
} as const;

export function defaultPreferences(): CompassPreferences {
  return {
    trueNorth: false,
    hapticFeedback: false,
    screenOrientationLocked: false,
    sightingMode: true,
    autoShowSensorStatusDialogEnabled: true,
    showMagneticFieldStrength: false,
    nightMode: 'follow_system',
  };
}

export class CompassSettingsRepository {
  private readonly storage: Storage;

  constructor(storage: Storage) {
    this.storage = storage;
  }

  load(): CompassPreferences {
    const def = defaultPreferences();
    const b = (k: string, fallback: boolean): boolean => {
      const raw = this.storage.getItem(k);
      return raw === null ? fallback : raw === 'true';
    };
    const nm = this.storage.getItem(PREF_KEYS.nightMode);
    return {
      trueNorth: b(PREF_KEYS.trueNorth, def.trueNorth),
      hapticFeedback: b(PREF_KEYS.hapticFeedback, def.hapticFeedback),
      screenOrientationLocked: b(PREF_KEYS.screenOrientationLocked, def.screenOrientationLocked),
      sightingMode: b(PREF_KEYS.sightingMode, def.sightingMode),
      autoShowSensorStatusDialogEnabled: b(
        PREF_KEYS.autoShowSensorStatusDialogEnabled,
        def.autoShowSensorStatusDialogEnabled,
      ),
      showMagneticFieldStrength: b(
        PREF_KEYS.showMagneticFieldStrength,
        def.showMagneticFieldStrength,
      ),
      nightMode: nm === 'light' || nm === 'dark' ? nm : 'follow_system',
    };
  }

  save(prefs: CompassPreferences): void {
    this.storage.setItem(PREF_KEYS.trueNorth, String(prefs.trueNorth));
    this.storage.setItem(PREF_KEYS.hapticFeedback, String(prefs.hapticFeedback));
    this.storage.setItem(PREF_KEYS.screenOrientationLocked, String(prefs.screenOrientationLocked));
    this.storage.setItem(PREF_KEYS.sightingMode, String(prefs.sightingMode));
    this.storage.setItem(
      PREF_KEYS.autoShowSensorStatusDialogEnabled,
      String(prefs.autoShowSensorStatusDialogEnabled),
    );
    this.storage.setItem(
      PREF_KEYS.showMagneticFieldStrength,
      String(prefs.showMagneticFieldStrength),
    );
    this.storage.setItem(PREF_KEYS.nightMode, prefs.nightMode);
  }
}

export class CompassViewModel {
  prefs: CompassPreferences;
  reading: CompassReading = initialReading();
  sensorAccuracy: SensorAccuracy = SensorAccuracy.Unknown;
  shouldAutoShowSensorStatusDialog = false;
  magneticFieldStrength: number | null = null;
  expectedMagneticFieldStrength: number | null = null;
  location: GeoLocation | null = null;
  locationStatus: LocationStatus = 'not_present';
  displayRotation: DisplayRotation = 0;

  private readonly repo: CompassSettingsRepository;
  private readonly fieldFilter = new MagneticFieldStrengthFilter();
  private readonly hapticTracker = new CompassHapticTracker();
  private latestMatrix: number[] | null = null;
  private sensorDialogShownForCurrentDrop = false;
  private readonly triggerVibrate?: () => void;

  constructor(storage: Storage, triggerVibrate?: () => void) {
    this.repo = new CompassSettingsRepository(storage);
    this.prefs = this.repo.load();
    this.triggerVibrate = triggerVibrate;
  }

  private persist(): void {
    this.repo.save(this.prefs);
  }

  setRotationVector(vector: RotationVector, displayRotation?: DisplayRotation): void {
    if (displayRotation !== undefined) this.displayRotation = displayRotation;
    const matrix = remappedRotationMatrix(vector, this.displayRotation);
    this.latestMatrix = matrix;
    this.recalculateReading();
    const hapticTick = this.hapticTracker.update(
      this.prefs.hapticFeedback,
      this.reading.azimuth,
    );
    if (hapticTick) this.triggerVibrate?.();
  }

  setDirectDeviceToWorldMatrix(matrix: number[]): void {
    this.latestMatrix = matrix;
    this.recalculateReading();
    const hapticTick = this.hapticTracker.update(
      this.prefs.hapticFeedback,
      this.reading.azimuth,
    );
    if (hapticTick) this.triggerVibrate?.();
  }

  setMagneticField(x: number, y: number, z: number): void {
    this.magneticFieldStrength = this.fieldFilter.next(x, y, z);
  }

  setSensorAccuracy(accuracy: SensorAccuracy): void {
    this.sensorAccuracy = accuracy;
    if (accuracy === SensorAccuracy.High) {
      this.sensorDialogShownForCurrentDrop = false;
    } else if (
      isAccuracyWarning(accuracy) &&
      !this.sensorDialogShownForCurrentDrop &&
      this.prefs.autoShowSensorStatusDialogEnabled
    ) {
      this.sensorDialogShownForCurrentDrop = true;
      this.shouldAutoShowSensorStatusDialog = true;
    }
  }

  setLocation(fix: GeoLocation): void {
    this.location = fix;
    this.locationStatus = 'present';
    this.expectedMagneticFieldStrength = totalFieldMicrotesla(fix);
    this.recalculateReading();
  }

  setLocationStatus(status: LocationStatus): void {
    this.locationStatus = status;
  }

  setTrueNorth(enabled: boolean): void {
    this.prefs.trueNorth = enabled;
    this.persist();
    this.recalculateReading();
  }

  setHapticFeedback(enabled: boolean): void {
    this.prefs.hapticFeedback = enabled;
    if (!enabled) this.hapticTracker.reset();
    this.persist();
  }

  setScreenOrientationLocked(enabled: boolean): void {
    this.prefs.screenOrientationLocked = enabled;
    this.persist();
  }

  setSightingMode(enabled: boolean): void {
    this.prefs.sightingMode = enabled;
    this.persist();
    this.recalculateReading();
  }

  setAutoShowSensorStatusDialog(enabled: boolean): void {
    this.prefs.autoShowSensorStatusDialogEnabled = enabled;
    this.persist();
  }

  setShowMagneticFieldStrength(enabled: boolean): void {
    this.prefs.showMagneticFieldStrength = enabled;
    this.persist();
  }

  setNightMode(mode: 'follow_system' | 'light' | 'dark'): void {
    this.prefs.nightMode = mode;
    this.persist();
  }

  private recalculateReading(): void {
    if (!this.latestMatrix) return;
    const declination =
      this.prefs.trueNorth && this.location ? declinationFor(this.location) : 0.0;
    this.reading = nextCompassReading(
      this.reading,
      this.latestMatrix,
      declination,
      this.prefs.sightingMode,
    );
  }

  /** Convenience simulation helper for desktop demos and E2E testing. */
  simulateHeading(headingDegrees: number, tiltDegrees = 0, rollDegrees = 0): void {
    const yaw = (-headingDegrees * Math.PI) / 180.0;
    const tilt = (tiltDegrees * Math.PI) / 180.0;
    const roll = (rollDegrees * Math.PI) / 180.0;
    // Build simple device-to-world matrix for testing
    const cy = Math.cos(yaw);
    const sy = Math.sin(yaw);
    const ct = Math.cos(tilt);
    const st = Math.sin(tilt);
    const cr = Math.cos(roll);
    const sr = Math.sin(roll);
    const matrix = [
      cy * cr - sy * st * sr,
      -sy * ct,
      cy * sr + sy * st * cr,
      sy * cr + cy * st * sr,
      cy * ct,
      sy * sr - cy * st * cr,
      -ct * sr,
      st,
      ct * cr,
    ];
    this.setDirectDeviceToWorldMatrix(matrix);
  }

  /** Builds a device-to-world matrix whose azimuth directly equals `bearingDegrees` with chosen tilt. */
  setBearingForSimulation(bearingDegrees: number, tiltDegrees = 0): void {
    const az = (bearingDegrees * Math.PI) / 180.0;
    const t = (tiltDegrees * Math.PI) / 180.0;
    const c = Math.cos(t);
    const s = Math.sin(t);
    // In flat mode (tilt=0), azimuth = atan2(r[1], r[4]) = bearingDegrees, r[8] = cos(tilt)
    // Column 1 = (sin(az)*c, cos(az)*c, -s) -> r[1]=sin(az)*c, r[4]=cos(az)*c, r[7]=-s
    // Column 2 = (sin(az)*s, cos(az)*s, c)  -> r[2]=sin(az)*s, r[5]=cos(az)*s, r[8]=c
    const matrix = [
      Math.cos(az),
      Math.sin(az) * c,
      Math.sin(az) * s,
      -Math.sin(az),
      Math.cos(az) * c,
      Math.cos(az) * s,
      0,
      -s,
      c,
    ];
    this.setDirectDeviceToWorldMatrix(matrix);
    // Provide a realistic Earth field vector (µT) during simulated orientation runs
    this.setMagneticField(24.0, 0.0, 41.0);
  }
}

export { CompassRegime };
