// SPDX-License-Identifier: GPL-3.0-only
// licenseRepository.ts - Bundled GPLv3 & third-party license repository ported from CompassCore/Licenses/LicenseRepository.swift

export interface LicenseEntry {
  name: string;
  identifier: string;
  url: string;
  content: string;
}

export const BUNDLED_THIRD_PARTY_LIBRARIES: Omit<LicenseEntry, 'content'>[] = [
  {
    name: 'AndroidX / Jetpack Compose',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'Kotlin Standard Library',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'Coroutines',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'Material Symbols',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'Butter Knife',
    identifier: 'BSD-3-Clause',
    url: 'https://opensource.org/licenses/BSD-3-Clause',
  },
  {
    name: 'DataStore',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'GeomagneticField (AOSP)',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'Timber',
    identifier: 'Apache-2.0',
    url: 'https://www.apache.org/licenses/LICENSE-2.0.txt',
  },
  {
    name: 'WMM-2020 Coefficients',
    identifier: 'Public Domain / NOAA',
    url: 'https://www.ncei.noaa.gov/products/world-magnetic-model',
  },
];

export class LicenseRepository {
  private readonly resources: Record<string, string>;

  constructor(resources: Record<string, string> = {}) {
    this.resources = resources;
  }

  getAppLicenseContent(): string {
    return this.resources['license_gpl_3_0.txt'] ?? 'GNU General Public License v3.0';
  }

  getThirdPartyLibraryNames(): string[] {
    return BUNDLED_THIRD_PARTY_LIBRARIES.map((l) => l.name).sort();
  }

  getThirdPartyLicenseContent(libraryName: string): string {
    const meta = BUNDLED_THIRD_PARTY_LIBRARIES.find((l) => l.name === libraryName);
    if (!meta) return '';
    if (meta.identifier === 'Apache-2.0' && this.resources['license_apache_2_0.txt']) {
      return this.resources['license_apache_2_0.txt'];
    }
    if (meta.identifier === 'BSD-3-Clause' && this.resources['license_bsd_3_clause.txt']) {
      return this.resources['license_bsd_3_clause.txt'];
    }
    return `${meta.name} — ${meta.identifier}\n${meta.url}`;
  }
}
