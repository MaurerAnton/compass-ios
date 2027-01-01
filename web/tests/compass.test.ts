// SPDX-License-Identifier: GPL-3.0-only
import { describe, expect, it } from 'vitest';
import {
  WMM_BASE_TIME_MS,
  computeGeomagnetic,
  declinationFor,
  totalFieldMicrotesla,
} from '../src/core/wmm';
import {
  Azimuth,
  CardinalDirection,
  CompassHapticTracker,
  MagneticFieldStrengthFilter,
  cardinalDirectionFor,
  cardinalShortLabel,
  closestNumberFromInterval,
  formatMagneticFieldStrength,
  isAzimuthBetweenTwoPoints,
  normalizeAngle,
  remapRotationMatrix,
  remappedRotationMatrix,
  rotationMatrixFromVector,
} from '../src/core/mathUtils';
import {
  CompassRegime,
  HINT_TO_SIGHTING_EXIT_DEGREES,
  ROSE_TO_SIGHTING_ENTER_DEGREES,
  SIGHTING_TO_HINT_ENTER_DEGREES,
  SIGHTING_TO_ROSE_EXIT_DEGREES,
  initialReading,
  nextCompassReading,
  nextRegime,
} from '../src/core/compassCalculator';
import {
  CompassSettingsRepository,
  CompassViewModel,
  SensorAccuracy,
  defaultPreferences,
  isAccuracyWarning,
} from '../src/core/compassSettings';
import {
  buildFigureEightPath,
  buildRoseLabels,
  buildRoseTicks,
  computeCompassRoseMetrics,
  computeStripGeometry,
  formatAzimuthSummary,
  magneticVectorOverlay,
  normalizeAngle as geoNormalize,
  polarPoint,
  stripXForDegree,
} from '../src/core/compassGeometry';
import {
  orientationToRotationVector,
  screenOrientationToDisplayRotation,
} from '../src/core/compassSensorBridge';
import { LicenseRepository } from '../src/core/licenseRepository';
import {
  CircularHeadingSmoother,
  approximateSunPosition,
  ecefToGeodetic,
  geodeticToEcef,
  haversineDistanceKm,
  initialBearingDeg,
  nedToFieldMetrics,
} from '../src/core/compassAnalytics';

class MemoryStorage implements Storage {
  private map = new Map<string, string>();
  get length(): number {
    return this.map.size;
  }
  clear(): void {
    this.map.clear();
  }
  getItem(key: string): string | null {
    return this.map.has(key) ? this.map.get(key)! : null;
  }
  key(index: number): string | null {
    return Array.from(this.map.keys())[index] ?? null;
  }
  removeItem(key: string): void {
    this.map.delete(key);
  }
  setItem(key: string, value: string): void {
    this.map.set(key, value);
  }
}

const WMM_REF_TS = Date.UTC(2020, 0, 1);

describe('World Magnetic Model (WMM-2020)', () => {
  it('produces accurate declinations for Berlin, Quito, and Sydney', () => {
    const berlin = declinationFor({
      latitude: 52.52,
      longitude: 13.405,
      altitude: 34,
      timestampMilliseconds: WMM_REF_TS,
    });
    const quito = declinationFor({
      latitude: -0.18,
      longitude: -78.47,
      altitude: 2850,
      timestampMilliseconds: WMM_REF_TS,
    });
    const sydney = declinationFor({
      latitude: -33.87,
      longitude: 151.21,
      altitude: 58,
      timestampMilliseconds: WMM_REF_TS,
    });
    expect(berlin).toBeGreaterThan(2.0);
    expect(berlin).toBeLessThan(6.0);
    expect(quito).toBeLessThan(-3.0);
    expect(quito).toBeGreaterThan(-7.0);
    expect(sydney).toBeGreaterThan(10.0);
    expect(sydney).toBeLessThan(16.0);

    const total = totalFieldMicrotesla({
      latitude: 52.52,
      longitude: 13.405,
      altitude: 34,
      timestampMilliseconds: WMM_REF_TS,
    });
    expect(total).toBeGreaterThan(40.0);
    expect(total).toBeLessThan(55.0);
    // Secular variation changes declination slightly by 2030
    const berlin2030 = declinationFor({
      latitude: 52.52,
      longitude: 13.405,
      altitude: 34,
      timestampMilliseconds: WMM_BASE_TIME_MS + 10 * 365.25 * 86_400_000,
    });
    expect(berlin2030).not.toBeCloseTo(berlin, 1);
    const raw = computeGeomagnetic(52.52, 13.405, 34, WMM_REF_TS);
    expect(raw.totalIntensityNanoTesla).toBeGreaterThan(40000);
  });
});

describe('Azimuth, MathUtils, Haptics, and Field Filter', () => {
  it('normalizes angles and computes 16-point cardinal sectors', () => {
    expect(normalizeAngle(-10)).toBeCloseTo(350, 5);
    expect(normalizeAngle(370)).toBeCloseTo(10, 5);
    expect(cardinalDirectionFor(0)).toBe(CardinalDirection.North);
    expect(cardinalDirectionFor(90)).toBe(CardinalDirection.East);
    expect(cardinalDirectionFor(180)).toBe(CardinalDirection.South);
    expect(cardinalDirectionFor(270)).toBe(CardinalDirection.West);
    expect(cardinalDirectionFor(45)).toBe(CardinalDirection.NE);
    expect(cardinalShortLabel(CardinalDirection.NNW)).toBe('NNW');
    const az = new Azimuth(359.6);
    expect(az.roundedDegrees).toBe(0);
    expect(Azimuth.shortestDelta(new Azimuth(350), new Azimuth(10))).toBeCloseTo(20, 5);
    expect(Azimuth.shortestDelta(new Azimuth(10), new Azimuth(350))).toBeCloseTo(-20, 5);
    expect(closestNumberFromInterval(11.2, 2.0)).toBe(12);
    expect(isAzimuthBetweenTwoPoints(new Azimuth(1), new Azimuth(358), new Azimuth(2))).toBe(true);
    expect(isAzimuthBetweenTwoPoints(new Azimuth(10), new Azimuth(358), new Azimuth(2))).toBe(false);
    expect(formatMagneticFieldStrength(47.6)).toBe('48\u00A0µT');
  });

  it('remaps rotation matrices and converts rotation vectors accurately', () => {
    const r0 = remappedRotationMatrix({ x: 0, y: 0, z: 0 }, 0);
    expect(r0[0]).toBeCloseTo(1, 5);
    expect(r0[4]).toBeCloseTo(1, 5);
    expect(r0[8]).toBeCloseTo(1, 5);

    const r90 = remapRotationMatrix(r0, 90);
    // rotation 90 swaps axes: row0 = col1, row1 = -col0
    expect(r90[1]).toBeCloseTo(1, 5);
    expect(r90[3]).toBeCloseTo(-1, 5);
    expect(r90[8]).toBeCloseTo(1, 5);

    expect(rotationMatrixFromVector({ x: 0, y: 0, z: 0 })).toEqual([
      1, 0, 0, 0, 1, 0, 0, 0, 1,
    ]);
  });

  it('smooths magnetic field and fires haptic ticks every 2 degrees', () => {
    const f = new MagneticFieldStrengthFilter();
    expect(f.next(3, 4, 0)).toBeCloseTo(5, 5);
    expect(f.next(10, 0, 0)).toBeCloseTo(5 + 0.25 * 5, 5);

    const tracker = new CompassHapticTracker();
    // First enable seeds silently
    expect(tracker.update(true, new Azimuth(10))).toBe(false);
    expect(tracker.update(true, new Azimuth(11))).toBe(false);
    expect(tracker.update(true, new Azimuth(12.5))).toBe(true);
    // Disabling resets silently
    expect(tracker.update(false, new Azimuth(20))).toBe(false);
    expect(tracker.update(true, new Azimuth(250))).toBe(false);
  });
});

describe('CompassReadingCalculator, Hysteresis, and ViewModel', () => {
  it('applies exact asymmetric hysteresis thresholds and sighting toggle', () => {
    expect(nextRegime(CompassRegime.Rose, ROSE_TO_SIGHTING_ENTER_DEGREES - 1, true)).toBe(
      CompassRegime.Rose,
    );
    expect(nextRegime(CompassRegime.Rose, SIGHTING_TO_HINT_ENTER_DEGREES + 1, true)).toBe(
      CompassRegime.Hint,
    );
    expect(nextRegime(CompassRegime.Sighting, SIGHTING_TO_ROSE_EXIT_DEGREES - 1, true)).toBe(
      CompassRegime.Rose,
    );
    expect(nextRegime(CompassRegime.Sighting, 60, true)).toBe(CompassRegime.Sighting);
    expect(nextRegime(CompassRegime.Sighting, 65, true)).toBe(CompassRegime.Sighting);
    expect(nextRegime(CompassRegime.Hint, HINT_TO_SIGHTING_EXIT_DEGREES - 1, true)).toBe(
      CompassRegime.Sighting,
    );
    expect(nextRegime(CompassRegime.Hint, 120, true)).toBe(CompassRegime.Hint);
    // Sighting mode off: jumps Rose <-> Hint only
    expect(nextRegime(CompassRegime.Rose, 90, false)).toBe(CompassRegime.Rose);
    expect(nextRegime(CompassRegime.Rose, 131, false)).toBe(CompassRegime.Hint);
    expect(nextRegime(CompassRegime.Hint, 60, false)).toBe(CompassRegime.Hint);
    expect(nextRegime(CompassRegime.Hint, 40, false)).toBe(CompassRegime.Rose);
  });

  it('computes azimuth, declination, and reliability from flat rotation matrix', () => {
    const flatNorth = [
      1, 0, 0,
      0, 1, 0,
      0, 0, 1,
    ];
    const r1 = nextCompassReading(initialReading(), flatNorth, 0, true);
    expect(r1.azimuth.degrees).toBeCloseTo(0, 4);
    expect(r1.regime).toBe(CompassRegime.Rose);
    expect(r1.reliable).toBe(true);
    const r2 = nextCompassReading(initialReading(), flatNorth, 10, true);
    expect(r2.azimuth.degrees).toBeCloseTo(10, 4);
    expect(() => nextCompassReading(initialReading(), [1, 2], 0, true)).toThrow();
  });

  it('persists preferences and drives sensor accuracy & location sync in CompassViewModel', () => {
    const storage = new MemoryStorage();
    const repo = new CompassSettingsRepository(storage);
    expect(repo.load()).toEqual(defaultPreferences());

    let vibrated = 0;
    const vm = new CompassViewModel(storage, () => vibrated++);
    vm.setHapticFeedback(true);
    vm.setBearingForSimulation(0, 0);
    vm.setBearingForSimulation(10, 0);
    vm.setBearingForSimulation(20, 0);
    expect(vibrated).toBeGreaterThanOrEqual(1);

    vm.setTrueNorth(true);
    vm.setLocation({
      latitude: 52.52,
      longitude: 13.405,
      altitude: 34,
      timestampMilliseconds: WMM_REF_TS,
    });
    expect(vm.expectedMagneticFieldStrength).toBeGreaterThan(40);
    expect(vm.locationStatus).toBe('present');

    vm.setMagneticField(25, 0, 25);
    expect(vm.magneticFieldStrength).toBeGreaterThan(30);

    // Accuracy warning auto-shows dialog once per drop
    expect(isAccuracyWarning(SensorAccuracy.Low)).toBe(true);
    vm.setSensorAccuracy(SensorAccuracy.Low);
    expect(vm.shouldAutoShowSensorStatusDialog).toBe(true);
    vm.shouldAutoShowSensorStatusDialog = false;
    vm.setSensorAccuracy(SensorAccuracy.High);
    expect(vm.shouldAutoShowSensorStatusDialog).toBe(false);

    vm.setShowMagneticFieldStrength(true);
    vm.setNightMode('dark');

    const reloaded = new CompassSettingsRepository(storage).load();
    expect(reloaded.trueNorth).toBe(true);
    expect(reloaded.showMagneticFieldStrength).toBe(true);
    expect(reloaded.nightMode).toBe('dark');
  });
});

describe('Geometry, SensorBridge, LicenseRepository, and Analytics', () => {
  it('computes rose metrics, ticks, labels, and sighting strip coordinates', () => {
    const m = computeCompassRoseMetrics(600);
    expect(m.centerX).toBe(300);
    expect(m.outerRadius).toBeCloseTo(216, 3);
    const ticks = buildRoseTicks(m, 0);
    expect(ticks.length).toBe(180);
    expect(ticks[0].isRedNorth).toBe(true);
    const labels = buildRoseLabels(m, 0);
    expect(labels.some((l) => l.isCardinal && l.text === 'N')).toBe(true);
    expect(labels.some((l) => l.isCardinal && l.text === 'E')).toBe(true);
    expect(polarPoint(100, 100, 50, 90).x).toBeCloseTo(150, 5);
    expect(stripXForDegree(0, 0, 400)).toBeCloseTo(200, 5);
    expect(stripXForDegree(10, 0, 400)).toBeGreaterThan(200);
    const sg = computeStripGeometry(400, 200);
    expect(sg.visibleSpanDegrees).toBeGreaterThan(0);
    expect(buildFigureEightPath(100, 50, 80, 40, 16).length).toBe(17);
    expect(magneticVectorOverlay(45, 0, 48).formattedField).toContain('48');
    expect(formatAzimuthSummary(new Azimuth(90))).toBe('90° E');
    expect(geoNormalize(-5)).toBeCloseTo(355, 5);
  });

  it('converts orientation samples and display rotations, and loads licenses', () => {
    const vec = orientationToRotationVector({ alpha: 0, beta: 0, gamma: 0 });
    expect(vec).toEqual({ x: 0, y: 0, z: 0 });
    expect(screenOrientationToDisplayRotation(0)).toBe(0);
    expect(screenOrientationToDisplayRotation(90)).toBe(90);
    expect(screenOrientationToDisplayRotation(270)).toBe(270);

    const repo = new LicenseRepository({ 'license_gpl_3_0.txt': 'GPL-3.0 text' });
    expect(repo.getAppLicenseContent()).toBe('GPL-3.0 text');
    expect(repo.getThirdPartyLibraryNames().length).toBeGreaterThan(5);
    expect(repo.getThirdPartyLicenseContent('Kotlin Standard Library')).toContain('Apache');
  });

  it('performs geodetic/ECEF conversion, haversine distance, heading smoothing, and sun position', () => {
    const loc = { latitude: 52.52, longitude: 13.405, altitude: 34, timestampMilliseconds: WMM_REF_TS };
    const ecef = geodeticToEcef(loc);
    const back = ecefToGeodetic(ecef);
    expect(back.lat).toBeCloseTo(52.52, 4);
    expect(back.lon).toBeCloseTo(13.405, 4);
    expect(back.alt).toBeCloseTo(34, 1);

    const berlinToMunich = haversineDistanceKm(loc, {
      latitude: 48.1351,
      longitude: 11.582,
      altitude: 519,
      timestampMilliseconds: WMM_REF_TS,
    });
    expect(berlinToMunich).toBeGreaterThan(480);
    expect(berlinToMunich).toBeLessThan(540);
    expect(initialBearingDeg(loc, { ...loc, latitude: 53.52 })).toBeLessThan(10);

    const ned = nedToFieldMetrics(20, 10, -30);
    expect(ned.horizontal).toBeCloseTo(Math.hypot(20, 10), 5);
    expect(ned.total).toBeCloseTo(Math.sqrt(1400), 5);

    const sm = new CircularHeadingSmoother(0.5);
    const s1 = sm.push(359, 1000);
    expect(s1.smoothed).toBeCloseTo(359, 5);
    const s2 = sm.push(1, 2000);
    expect(s2.smoothed < 5 || s2.smoothed > 355).toBe(true);

    const sun = approximateSunPosition(loc);
    expect(sun.elevationDeg).toBeGreaterThan(-90);
    expect(sun.elevationDeg).toBeLessThan(90);
  });
});

import {
  CALIBRATION_CHECKLIST,
  CARDINAL_ABBREVIATIONS,
  INTERCARDINAL_ABBREVIATIONS,
  MATERIAL3_TEAL_DARK,
  MATERIAL3_TEAL_LIGHT,
  allCityCompassInfos,
  cityCompassInfo,
  declinationAdjustmentDescription,
  formatBearing,
} from '../src/core/compassPresets';
import {
  DeclinationGridCache,
  evaluateFieldHealth,
  headingJitterDegrees,
  sampleRouteWmm,
} from '../src/core/sensorDiagnostics';

describe('CityPresets, BearingFormatting, Diagnostics, and WMM Grid', () => {
  it('evaluates world city WMM presets and formats degrees/quadrant/mils', () => {
    const cities = allCityCompassInfos(WMM_REF_TS);
    expect(cities.length).toBeGreaterThanOrEqual(12);
    const berlin = cityCompassInfo(
      { id: 'berlin', name: 'Berlin', latitude: 52.52, longitude: 13.405, altitude: 34 },
      WMM_REF_TS,
    );
    expect(berlin.makesTrueNorthWest).toBe(true);
    expect(berlin.summary).toContain('Berlin');
    expect(declinationAdjustmentDescription(0.05)).toContain('closely align');
    expect(declinationAdjustmentDescription(4.2)).toContain('East');
    expect(declinationAdjustmentDescription(-3.5)).toContain('West');

    expect(formatBearing(45, 'degrees')).toBe('045° NE');
    expect(formatBearing(45, 'quadrant')).toBe('N 45° E');
    expect(formatBearing(135, 'quadrant')).toBe('S 45° E');
    expect(formatBearing(225, 'quadrant')).toBe('S 45° W');
    expect(formatBearing(315, 'quadrant')).toBe('N 45° W');
    expect(formatBearing(180, 'mils')).toBe('3200 mil');

    expect(CARDINAL_ABBREVIATIONS.length).toBe(4);
    expect(INTERCARDINAL_ABBREVIATIONS.length).toBe(4);
    expect(CALIBRATION_CHECKLIST.length).toBe(4);
    expect(MATERIAL3_TEAL_LIGHT.ring).toBe('#006A6A');
    expect(MATERIAL3_TEAL_DARK.ring).toBe('#4DD0E1');
  });

  it('evaluates magnetic field interference health, bilinear grid declination, jitter, and route WMM', () => {
    expect(evaluateFieldHealth({
      measuredMicrotesla: 0,
      expectedMicrotesla: 48,
      accuracy: 'unknown',
      tiltDegrees: 0,
      reliable: false,
    }).health).toBe('unknown');

    const interfered = evaluateFieldHealth({
      measuredMicrotesla: 120,
      expectedMicrotesla: 48,
      accuracy: 'unreliable',
      tiltDegrees: 0,
      reliable: false,
    });
    expect(interfered.health).toBe('interfered');

    const good = evaluateFieldHealth({
      measuredMicrotesla: 48,
      expectedMicrotesla: 48,
      accuracy: 'high',
      tiltDegrees: 0,
      reliable: true,
    });
    expect(good.health).toBe('excellent');

    const cal = evaluateFieldHealth({
      measuredMicrotesla: 60,
      expectedMicrotesla: 48,
      accuracy: 'medium',
      tiltDegrees: 10,
      reliable: true,
    });
    expect(cal.health).toBe('calibrating');

    const grid = new DeclinationGridCache(50, 54, 11, 15, 3, 3, WMM_REF_TS);
    expect(grid.gridSize).toBe(9);
    const centerDec = grid.declinationAt(52, 13);
    expect(centerDec).toBeGreaterThan(2.0);
    expect(centerDec).toBeLessThan(6.0);
    expect(grid.getTimestamp()).toBe(WMM_REF_TS);

    expect(headingJitterDegrees([10])).toBe(0);
    expect(headingJitterDegrees([10, 10.5, 11.0])).toBeLessThan(0.1);

    const route = sampleRouteWmm([
      { name: 'A', latitude: 52.52, longitude: 13.405 },
      { name: 'B', latitude: 48.13, longitude: 11.58 },
    ], WMM_REF_TS);
    expect(route.length).toBe(2);
    expect(route[0].fieldMicrotesla).toBeGreaterThan(40);
  });
});

import {
  angleDeltaSigned,
  computeSessionQualityScore,
  computeTiltGuidance,
  describeRegime,
  formatCompassDiagnosticLine,
  formatFieldDelta,
  sampleDeclinationDrift,
} from '../src/core/compassHealth';

describe('CompassHealth diagnostics, tilt guidance, and drift', () => {
  it('computes tilt guidance, session quality score, and formatted diagnostics', () => {
    expect(computeTiltGuidance(CompassRegime.Rose, 12).targetLabel).toBe('Flat Compass Rose');
    expect(computeTiltGuidance(CompassRegime.Sighting, 90).degreesToTarget).toBe(0);
    expect(computeTiltGuidance(CompassRegime.Hint, 120).targetLabel).toBe('Hold Level');
    expect(describeRegime(CompassRegime.Sighting)).toBe('Sighting Strip');
    expect(angleDeltaSigned(350, 10)).toBeCloseTo(20, 5);
    expect(angleDeltaSigned(10, 350)).toBeCloseTo(-20, 5);
    expect(formatFieldDelta(50, 48)).toContain('+2.0 µT');
    expect(formatFieldDelta(null, 48)).toBe('N/A');

    const goodScore = computeSessionQualityScore({
      azimuthDegrees: 45,
      sightingBearingDegrees: 45,
      tiltDegrees: 5,
      rollDegrees: 0,
      regime: CompassRegime.Rose,
      reliable: true,
      accuracy: 'high',
      measuredFieldMicrotesla: 48,
      expectedFieldMicrotesla: 48,
      displayRotation: 0,
      trueNorthEnabled: true,
      hasLocation: true,
      timestampMs: WMM_REF_TS,
    });
    expect(goodScore.score).toBe(100);
    expect(goodScore.grade).toBe('excellent');
    expect(goodScore.factors.length).toBeGreaterThanOrEqual(3);

    const line = formatCompassDiagnosticLine({
      azimuthDegrees: 90,
      sightingBearingDegrees: 90,
      tiltDegrees: 2,
      rollDegrees: 0,
      regime: CompassRegime.Rose,
      reliable: true,
      accuracy: 'high',
      measuredFieldMicrotesla: 48,
      expectedFieldMicrotesla: 48,
      displayRotation: 0,
      trueNorthEnabled: false,
      hasLocation: false,
      timestampMs: WMM_REF_TS,
    });
    expect(line).toContain('Magnetic North');
    expect(line).toContain('090°');
  });

  it('samples multi-year WMM declination drift', () => {
    const drift = sampleDeclinationDrift(52.52, 13.405, 34, 2020, 2025, 1, (lat, lon, alt, ts) => {
      const g = computeGeomagnetic(lat, lon, alt, ts);
      return { declination: g.declination, totalMicrotesla: g.totalIntensityNanoTesla / 1000 };
    });
    expect(drift.points.length).toBeGreaterThanOrEqual(5);
    expect(drift.maxDeclinationDeg).toBeGreaterThanOrEqual(drift.minDeclinationDeg);
    expect(Number.isFinite(drift.driftDegPerYear)).toBe(true);
  });
});
