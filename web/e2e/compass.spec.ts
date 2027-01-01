// SPDX-License-Identifier: GPL-3.0-only
import { expect, test } from '@playwright/test';

test('renders compass rose, updates heading via simulation, switches regimes, settings, and status dialog', async ({ page }) => {
  await page.goto('/');
  await expect(page.getByTestId('compass-canvas')).toBeVisible();
  await expect(page.getByTestId('azimuth-degrees')).toHaveText('0°');
  await expect(page.getByTestId('azimuth-cardinal')).toContainText('North');

  // Simulate heading to 90° (East) via slider
  await page.getByTestId('sim-heading-slider').fill('90');
  await page.getByTestId('sim-heading-slider').dispatchEvent('input');
  await expect(page.getByTestId('azimuth-degrees')).toHaveText('90°');
  await expect(page.getByTestId('azimuth-cardinal')).toContainText('East');

  // Cycle tilt: Flat -> Upright (85°) -> Sighting regime
  await page.getByTestId('btn-sim-tilt').click();
  await expect(page.getByTestId('compass-regime-sighting')).toBeVisible();

  // Cycle tilt: Upright -> Face-down (140°) -> Hint regime with Hold your phone level
  await page.getByTestId('btn-sim-tilt').click();
  await expect(page.getByTestId('compass-regime-hint')).toBeVisible();
  await expect(page.getByTestId('hold-level-hint')).toBeVisible();

  // Cycle back to Flat -> Rose
  await page.getByTestId('btn-sim-tilt').click();
  await expect(page.getByTestId('compass-regime-rose')).toBeVisible();

  // Sensor status dialog shows calibration diagram
  await page.getByTestId('btn-sensor-status').click();
  await expect(page.getByTestId('calibration-diagram')).toBeVisible();
  await page.getByTestId('modal-close').click();

  // Open Settings, enable Magnetic Field Strength + Dark theme, verify persistence after reload
  await page.getByTestId('btn-settings').click();
  await page.getByTestId('setting-show-field').check();
  await page.getByTestId('setting-theme').selectOption('dark');
  await page.getByTestId('modal-close').click();
  await expect(page.getByTestId('magnetic-field-strength')).toBeVisible();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');

  await page.reload();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  const manifestHref = await page.locator('link[rel="manifest"]').getAttribute('href');
  expect(manifestHref).toContain('manifest');
});
