// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - LicenseRepositoryTest.kt

import XCTest
@testable import CompassCore

final class LicenseRepositoryTests: XCTestCase {

    private func thirdPartyLicenseFixture(_ libraries: [(String, String)]) -> (metadata: String, licenses: String) {
        var licenses = ""
        var metadataLines: [String] = []
        for (name, content) in libraries {
            let offset = licenses.utf8.count
            licenses.append(content)
            let length = content.utf8.count
            metadataLines.append("\(offset):\(length) \(name)")
        }
        return (metadataLines.joined(separator: "\n"), licenses)
    }

    func testGetAppLicenseContentReadsGplResource() {
        let repo = LicenseRepository { resource in
            resource == "license_gpl_3_0" ? "GPL v3 license text" : nil
        }
        XCTAssertEqual("GPL v3 license text", repo.getAppLicenseContent())
    }

    func testGetThirdPartyLibraryNamesCombinesParsedAndManualLibrariesSortedAlphabetically() {
        let fixture = thirdPartyLicenseFixture([("Zeta", "zeta license"), ("Alpha", "alpha license")])
        let repo = LicenseRepository { resource in
            switch resource {
            case "third_party_license_metadata": return fixture.metadata
            case "third_party_licenses": return fixture.licenses
            default: return nil
            }
        }
        XCTAssertEqual(["Alpha", "Material Symbols", "Zeta"], repo.getThirdPartyLibraryNames())
    }

    func testGetThirdPartyLicenseContentReturnsManualResourceForMaterialSymbols() {
        let repo = LicenseRepository { resource in
            resource == "license_apache_2_0" ? "Apache 2.0 text" : nil
        }
        XCTAssertEqual("Apache 2.0 text", repo.getThirdPartyLicenseContent(libraryName: "Material Symbols"))
    }

    func testGetThirdPartyLicenseContentMapsKnownLicenseUrlToBundledLicenseText() {
        let fixture = thirdPartyLicenseFixture([
            ("SomeLib", "https://opensource.org/licenses/BSD-3-Clause")
        ])
        let repo = LicenseRepository { resource in
            switch resource {
            case "third_party_license_metadata": return fixture.metadata
            case "third_party_licenses": return fixture.licenses
            case "license_bsd_3_clause": return "BSD 3-Clause text"
            default: return nil
            }
        }
        XCTAssertEqual("BSD 3-Clause text", repo.getThirdPartyLicenseContent(libraryName: "SomeLib"))
    }

    func testGetThirdPartyLicenseContentReturnsRawLicenseTextForUnknownUrl() {
        let licenseContent = "Some custom license text that is not a known URL"
        let fixture = thirdPartyLicenseFixture([("CustomLib", licenseContent)])
        let repo = LicenseRepository { resource in
            switch resource {
            case "third_party_license_metadata": return fixture.metadata
            case "third_party_licenses": return fixture.licenses
            default: return nil
            }
        }
        XCTAssertEqual(licenseContent, repo.getThirdPartyLicenseContent(libraryName: "CustomLib"))
    }

    func testGetThirdPartyLicenseContentReturnsEmptyStringForUnknownLibrary() {
        let fixture = thirdPartyLicenseFixture([])
        let repo = LicenseRepository { resource in
            switch resource {
            case "third_party_license_metadata": return fixture.metadata
            case "third_party_licenses": return fixture.licenses
            default: return nil
            }
        }
        XCTAssertEqual("", repo.getThirdPartyLicenseContent(libraryName: "DoesNotExist"))
    }

    func testBundledLicenseRepositoryReturnsGplAndMaterialSymbolsFromAppResources() {
        let repo = LicenseRepository.bundled(in: .main)
        let appLicense = repo.getAppLicenseContent()
        XCTAssertTrue(appLicense.contains("GNU GENERAL PUBLIC LICENSE"))

        let names = repo.getBundledThirdPartyLibraryNames()
        XCTAssertTrue(names.contains("Material Symbols"))
        XCTAssertEqual(names, names.sorted())

        let materialSymbolsLicense = repo.getBundledThirdPartyLicenseContent(libraryName: "Material Symbols")
        XCTAssertTrue(materialSymbolsLicense.contains("Apache License"))
    }
}
