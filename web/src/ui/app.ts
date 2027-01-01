// SPDX-License-Identifier: GPL-3.0-only
// app.ts - Complete responsive Compass PWA UI with Canvas rose, sighting strip & simulation driver

import '../styles.css';
import {
  CompassRegime,
  CompassViewModel,
  SensorAccuracy,
} from '../core/compassSettings';
import {
  buildFigureEightPath,
  buildRoseLabels,
  buildRoseTicks,
  computeCompassRoseMetrics,
  formatAzimuthSummary,
  magneticVectorOverlay,
  stripXForDegree,
} from '../core/compassGeometry';
import {
  BrowserCompassSensorBridge,
} from '../core/compassSensorBridge';
import { type RotationVector } from '../core/mathUtils';
import { cardinalShortLabel, formatMagneticFieldStrength } from '../core/mathUtils';
import { LicenseRepository } from '../core/licenseRepository';

function el<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  attrs: Record<string, string> = {},
  text?: string,
): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') node.className = v;
    else node.setAttribute(k, v);
  }
  if (text !== undefined) node.textContent = text;
  return node;
}

function applyTheme(vm: CompassViewModel): void {
  const root = document.documentElement;
  const prefersDark =
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-color-scheme: dark)').matches;
  const dark =
    vm.prefs.nightMode === 'dark' ||
    (vm.prefs.nightMode === 'follow_system' && prefersDark);
  root.setAttribute('data-theme', dark ? 'dark' : 'light');
}

function openModal(
  title: string,
  closeLabel: string,
  buildBody: (body: HTMLElement, close: () => void) => void,
): void {
  const backdrop = el('div', { class: 'modal-backdrop', role: 'dialog', 'aria-modal': 'true' });
  const card = el('div', { class: 'modal-card' });
  const header = el('div', { class: 'modal-header' });
  header.appendChild(el('h2', {}, title));
  const closeBtn = el('button', { class: 'btn', 'data-testid': 'modal-close' }, closeLabel);
  const close = (): void => backdrop.remove();
  closeBtn.addEventListener('click', close);
  header.appendChild(closeBtn);
  const body = el('div', { class: 'modal-body' });
  buildBody(body, close);
  card.append(header, body);
  backdrop.appendChild(card);
  backdrop.addEventListener('click', (e) => {
    if (e.target === backdrop) close();
  });
  document.body.appendChild(backdrop);
}

async function loadLicenseResources(): Promise<Record<string, string>> {
  const files = [
    'license_gpl_3_0.txt',
    'license_apache_2_0.txt',
    'license_bsd_3_clause.txt',
    'license_lgpl_gpl_3_0.txt',
  ];
  const out: Record<string, string> = {};
  await Promise.all(
    files.map(async (name) => {
      try {
        const res = await fetch(`./licenses/${name}`);
        if (res.ok) out[name] = await res.text();
      } catch {
        // Optional fallback
      }
    }),
  );
  return out;
}

function drawCompassCanvas(
  canvas: HTMLCanvasElement,
  vm: CompassViewModel,
  activeRotation: RotationVector | null,
): void {
  const ctx = canvas.getContext('2d');
  if (!ctx) return;
  const size = canvas.width;
  const m = computeCompassRoseMetrics(size);
  const reading = vm.reading;
  const style = getComputedStyle(document.documentElement);
  const surface = style.getPropertyValue('--surface').trim() || '#f3edf7';
  const textColor = style.getPropertyValue('--text').trim() || '#1c1b1f';
  const mutedColor = style.getPropertyValue('--muted').trim() || '#625b71';
  const primaryColor = style.getPropertyValue('--primary').trim() || '#006a6a';
  const errorColor = style.getPropertyValue('--error').trim() || '#ba1a1a';

  ctx.clearRect(0, 0, size, size);
  ctx.fillStyle = surface;
  ctx.fillRect(0, 0, size, size);

  if (reading.regime === CompassRegime.Rose) {
    for (const tick of buildRoseTicks(m, reading.azimuth.degrees)) {
      ctx.strokeStyle = tick.isRedNorth ? errorColor : tick.isMajor ? textColor : mutedColor;
      ctx.lineWidth = tick.isRedNorth ? 3.2 : tick.isMajor ? 2.0 : 1.1;
      ctx.beginPath();
      ctx.moveTo(tick.inner.x, tick.inner.y);
      ctx.lineTo(tick.outer.x, tick.outer.y);
      ctx.stroke();
    }
    for (const lbl of buildRoseLabels(m, reading.azimuth.degrees)) {
      ctx.save();
      ctx.translate(lbl.x, lbl.y);
      ctx.rotate((reading.azimuth.degrees * Math.PI) / 180.0);
      ctx.fillStyle = lbl.isRedNorth ? errorColor : textColor;
      ctx.font = lbl.isCardinal
        ? `700 ${Math.max(14, size * 0.055)}px sans-serif`
        : `500 ${Math.max(9, size * 0.028)}px sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(lbl.text, 0, 0);
      ctx.restore();
    }

    // Center needle pointing to magnetic/true north
    const needleRad = (reading.azimuth.degrees * Math.PI) / 180.0;
    ctx.save();
    ctx.translate(m.centerX, m.centerY);
    ctx.rotate(needleRad);
    // North red half
    ctx.fillStyle = errorColor;
    ctx.beginPath();
    ctx.moveTo(0, -m.needleLength);
    ctx.lineTo(m.needleWidth, 0);
    ctx.lineTo(-m.needleWidth, 0);
    ctx.closePath();
    ctx.fill();
    // South primary half
    ctx.fillStyle = primaryColor;
    ctx.beginPath();
    ctx.moveTo(0, m.needleLength);
    ctx.lineTo(m.needleWidth, 0);
    ctx.lineTo(-m.needleWidth, 0);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = surface;
    ctx.beginPath();
    ctx.arc(0, 0, m.needleWidth * 0.45, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  } else if (reading.regime === CompassRegime.Sighting) {
    // Sighting compass strip horizontally across canvas
    const stripY = m.centerY;
    const stripH = size * 0.34;
    const bearing = reading.sightingBearing.degrees;
    ctx.fillStyle = textColor;
    ctx.font = `700 ${size * 0.085}px sans-serif`;
    ctx.textAlign = 'center';
    ctx.fillText(`${reading.sightingBearing.roundedDegrees}°`, m.centerX, stripY - stripH * 0.7);
    ctx.font = `600 ${size * 0.045}px sans-serif`;
    ctx.fillStyle = mutedColor;
    ctx.fillText(
      cardinalShortLabel(reading.sightingBearing.cardinalDirection),
      m.centerX,
      stripY + stripH * 0.92,
    );

    const pitch = 5;
    const pPD = size / 60;
    for (let deg = 0; deg < 360; deg += pitch) {
      const x = stripXForDegree(deg, bearing, size, pitch);
      if (x < size * 0.08 || x > size * 0.92) continue;
      const isMajor = deg % 30 === 0;
      const isCardinal = deg % 90 === 0;
      ctx.strokeStyle = deg === 0 ? errorColor : textColor;
      ctx.lineWidth = isCardinal ? 2.6 : isMajor ? 1.8 : 1.0;
      ctx.beginPath();
      ctx.moveTo(x, stripY);
      ctx.lineTo(x, stripY + (isCardinal ? stripH * 0.45 : stripH * 0.26));
      ctx.stroke();
      if (isMajor) {
        ctx.fillStyle = textColor;
        ctx.font = `600 ${size * 0.036}px sans-serif`;
        ctx.fillText(String(deg), x, stripY - stripH * 0.14);
      }
    }
    void pPD;
  } else {
    // Hold level hint: dimmed frozen rose
    ctx.save();
    ctx.globalAlpha = 0.28;
    const dimMetrics = computeCompassRoseMetrics(size);
    for (const tick of buildRoseTicks(dimMetrics, 0)) {
      ctx.strokeStyle = textColor;
      ctx.lineWidth = 1.2;
      ctx.beginPath();
      ctx.moveTo(tick.inner.x, tick.inner.y);
      ctx.lineTo(tick.outer.x, tick.outer.y);
      ctx.stroke();
    }
    ctx.restore();
    const label = el('div', { class: 'hold-hint' }, 'Hold your phone level');
    void label;
  }

  if (activeRotation) {
    const overlay = magneticVectorOverlay(reading.azimuth.degrees, reading.tilt, vm.magneticFieldStrength);
    void overlay;
  }
}

async function main(): Promise<void> {
  const root = document.getElementById('app');
  if (!root) return;

  const vm = new CompassViewModel(window.localStorage, () => {
    if (typeof navigator !== 'undefined' && 'vibrate' in navigator) {
      try {
        navigator.vibrate(12);
      } catch {
        // ignore
      }
    }
  });
  const bridge = new BrowserCompassSensorBridge(vm);
  const licenseRepo = new LicenseRepository(await loadLicenseResources());
  let simBearing = 0;
  let simTilt = 0;
  let simEnabled = false;

  // Apply deterministic initial orientation
  vm.setBearingForSimulation(0, 0);

  const render = (): void => {
    applyTheme(vm);
    root.innerHTML = '';

    // Top bar
    const bar = el('header', { class: 'top-bar' });
    bar.appendChild(el('h1', {}, 'Compass'));
    const actions = el('div', { class: 'top-actions' });

    const trueNorthBtn = el(
      'button',
      {
        class: `btn${vm.prefs.trueNorth ? ' active' : ''}`,
        'data-testid': 'btn-true-north',
        title: 'Toggle True North',
      },
      vm.prefs.trueNorth ? 'True N' : 'Mag N',
    );
    trueNorthBtn.addEventListener('click', () => {
      const next = !vm.prefs.trueNorth;
      vm.setTrueNorth(next);
      if (next) bridge.requestLocationRefresh();
      else vm.setLocationStatus('not_present');
      render();
    });
    actions.appendChild(trueNorthBtn);

    const statusBtn = el('button', { class: 'btn', 'data-testid': 'btn-sensor-status' }, 'Status');
    statusBtn.addEventListener('click', () => openSensorStatusDialog(vm));
    actions.appendChild(statusBtn);

    const settingsBtn = el('button', { class: 'btn', 'data-testid': 'btn-settings' }, 'Settings');
    settingsBtn.addEventListener('click', () => openSettingsModal(vm, render));
    actions.appendChild(settingsBtn);

    bar.appendChild(actions);
    root.appendChild(bar);

    // Compass stage
    const stage = el('main', {
      class: 'compass-stage',
      'data-testid': `compass-regime-${vm.reading.regime}`,
    });
    const canvas = el('canvas', {
      class: 'compass-canvas',
      width: '600',
      height: '600',
      'data-testid': 'compass-canvas',
    }) as HTMLCanvasElement;
    drawCompassCanvas(canvas, vm, null);
    stage.appendChild(canvas);

    if (vm.reading.regime === CompassRegime.Hint) {
      stage.appendChild(el('div', { class: 'hold-hint', 'data-testid': 'hold-level-hint' }, 'Hold your phone level'));
    }

    const readout = el('div', { class: 'azimuth-readout' });
    readout.appendChild(
      el(
        'div',
        { class: 'azimuth-degrees', 'data-testid': 'azimuth-degrees' },
        `${vm.reading.azimuth.roundedDegrees}°`,
      ),
    );
    readout.appendChild(
      el(
        'div',
        { class: 'azimuth-cardinal', 'data-testid': 'azimuth-cardinal' },
        `${vm.reading.azimuth.cardinalDirection} (${formatAzimuthSummary(vm.reading.azimuth)})`,
      ),
    );
    if (vm.prefs.showMagneticFieldStrength && vm.magneticFieldStrength !== null) {
      readout.appendChild(
        el(
          'div',
          { class: 'field-badge', 'data-testid': 'magnetic-field-strength' },
          formatMagneticFieldStrength(vm.magneticFieldStrength),
        ),
      );
    }
    stage.appendChild(readout);
    root.appendChild(stage);

    // Interactive simulation bar so desktop/Playwright users can test heading, tilt & regimes
    const simBar = el('div', { class: 'sim-bar', 'data-testid': 'sim-bar' });
    simBar.appendChild(el('span', {}, `Heading: ${simBearing}°`));
    const slider = el('input', {
      type: 'range',
      min: '0',
      max: '359',
      value: String(simBearing),
      'data-testid': 'sim-heading-slider',
      'aria-label': 'Simulate heading',
    }) as HTMLInputElement;
    slider.addEventListener('input', () => {
      simBearing = Number(slider.value);
      simEnabled = true;
      vm.setBearingForSimulation(simBearing, simTilt);
      render();
    });
    const tiltBtn = el(
      'button',
      { class: 'btn', 'data-testid': 'btn-sim-tilt', title: 'Cycle simulated tilt' },
      simTilt === 0 ? 'Flat' : simTilt < 120 ? 'Upright' : 'Face-down',
    );
    tiltBtn.addEventListener('click', () => {
      simEnabled = true;
      simTilt = simTilt === 0 ? 85 : simTilt < 120 ? 140 : 0;
      vm.setBearingForSimulation(simBearing, simTilt);
      render();
    });
    simBar.append(slider, tiltBtn);
    root.appendChild(simBar);
  };

  function openSensorStatusDialog(currentVm: CompassViewModel): void {
    openModal('Sensor Status', 'Close', (body) => {
      const rows: [string, string][] = [
        ['Accuracy', currentVm.sensorAccuracy],
        ['Location', currentVm.locationStatus.replace(/_/g, ' ')],
        [
          'Measured field',
          currentVm.magneticFieldStrength !== null
            ? formatMagneticFieldStrength(currentVm.magneticFieldStrength)
            : 'Unavailable',
        ],
        [
          'Expected here',
          currentVm.expectedMagneticFieldStrength !== null
            ? formatMagneticFieldStrength(currentVm.expectedMagneticFieldStrength)
            : 'Enable True North with location',
        ],
      ];
      for (const [k, v] of rows) {
        const row = el('div', { class: 'setting-row' });
        row.append(el('span', { style: 'color:var(--muted)' }, k), el('span', {}, v));
        body.appendChild(row);
      }
      const calTitle = el('strong', {}, 'Figure-eight calibration');
      const calCanvas = el('canvas', {
        width: '420',
        height: '140',
        style: 'width:100%;max-width:420px;border-radius:12px;background:var(--surface);',
        'data-testid': 'calibration-diagram',
      }) as HTMLCanvasElement;
      const ctx = calCanvas.getContext('2d');
      if (ctx) {
        const pts = buildFigureEightPath(210, 70, 170, 88, 72);
        ctx.strokeStyle = '#006a6a';
        ctx.lineWidth = 4;
        ctx.beginPath();
        pts.forEach((p, idx) => (idx === 0 ? ctx.moveTo(p.x, p.y) : ctx.lineTo(p.x, p.y)));
        ctx.stroke();
      }
      body.append(
        calTitle,
        calCanvas,
        el(
          'p',
          {},
          'Move your phone in a figure-eight pattern away from metal objects to improve compass accuracy.',
        ),
      );
      currentVm.shouldAutoShowSensorStatusDialog = false;
    });
  }

  function openSettingsModal(currentVm: CompassViewModel, rerender: () => void): void {
    openModal('Settings', 'Done', (body) => {
      const addToggle = (label: string, testId: string, get: () => boolean, set: (v: boolean) => void): void => {
        const row = el('label', { class: 'setting-row' });
        row.appendChild(el('span', {}, label));
        const input = el('input', { type: 'checkbox', 'data-testid': testId }) as HTMLInputElement;
        input.checked = get();
        input.addEventListener('change', () => {
          set(input.checked);
          rerender();
        });
        row.appendChild(input);
        body.appendChild(row);
      };

      addToggle(
        'True North',
        'setting-true-north',
        () => currentVm.prefs.trueNorth,
        (v: boolean) => {
          currentVm.setTrueNorth(v);
          if (v) bridge.requestLocationRefresh();
        },
      );
      addToggle(
        'Sighting mode',
        'setting-sighting-mode',
        () => currentVm.prefs.sightingMode,
        (v: boolean) => currentVm.setSightingMode(v),
      );
      addToggle(
        'Haptic feedback',
        'setting-haptics',
        () => currentVm.prefs.hapticFeedback,
        (v: boolean) => currentVm.setHapticFeedback(v),
      );
      addToggle(
        'Show magnetic field strength',
        'setting-show-field',
        () => currentVm.prefs.showMagneticFieldStrength,
        (v: boolean) => currentVm.setShowMagneticFieldStrength(v),
      );
      addToggle(
        'Screen orientation lock',
        'setting-orientation-lock',
        () => currentVm.prefs.screenOrientationLocked,
        (v: boolean) => currentVm.setScreenOrientationLocked(v),
      );
      addToggle(
        'Auto-show sensor status dialog',
        'setting-auto-dialog',
        () => currentVm.prefs.autoShowSensorStatusDialogEnabled,
        (v: boolean) => currentVm.setAutoShowSensorStatusDialog(v),
      );

      const themeRow = el('label', { class: 'setting-row' });
      themeRow.appendChild(el('span', {}, 'Theme'));
      const sel = el('select', { 'data-testid': 'setting-theme' }) as HTMLSelectElement;
      for (const [val, lbl] of [
        ['follow_system', 'Follow system'],
        ['light', 'Light'],
        ['dark', 'Dark'],
      ]) {
        const o = el('option', { value: val }, lbl) as HTMLOptionElement;
        if (val === currentVm.prefs.nightMode) o.selected = true;
        sel.appendChild(o);
      }
      sel.addEventListener('change', () => {
        currentVm.setNightMode(sel.value as 'follow_system' | 'light' | 'dark');
        rerender();
      });
      themeRow.appendChild(sel);
      body.appendChild(themeRow);

      const licRow = el('div', { class: 'setting-row' });
      licRow.appendChild(el('span', {}, 'Licenses'));
      const licBtn = el('button', { class: 'btn', 'data-testid': 'btn-licenses' }, 'View');
      licBtn.addEventListener('click', () => {
        openModal('Licenses', 'Close', (lb) => {
          lb.appendChild(el('strong', {}, 'Compass (GNU GPLv3)'));
          lb.appendChild(
            el('pre', { class: 'license-pre', 'data-testid': 'gpl-license' }, licenseRepo.getAppLicenseContent()),
          );
          const names = licenseRepo.getThirdPartyLibraryNames();
          const libSel = el('select', { 'data-testid': 'third-party-select' }) as HTMLSelectElement;
          for (const n of names) libSel.appendChild(el('option', { value: n }, n));
          const pre = el('pre', { class: 'license-pre', 'data-testid': 'third-party-license' }, '');
          const update = (): void => {
            pre.textContent = licenseRepo.getThirdPartyLicenseContent(libSel.value);
          };
          libSel.addEventListener('change', update);
          if (names.length > 0) update();
          lb.append(libSel, pre);
        });
      });
      licRow.appendChild(licBtn);
      body.appendChild(licRow);
    });
  }

  render();

  // Attempt real browser orientation sensors; gracefully keep simulation mode if unavailable in headless browser
  void bridge.start().then((started) => {
    if (started) {
      vm.setSensorAccuracy(SensorAccuracy.High);
    }
  });

  void simEnabled;
}

void main();

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void navigator.serviceWorker.register('./sw.js').catch(() => {});
  });
}
