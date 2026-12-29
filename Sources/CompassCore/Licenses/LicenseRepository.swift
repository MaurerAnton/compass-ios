// SPDX-License-Identifier: GPL-3.0-only
// Third-party and GPL license repository ported from LicenseRepository.kt.

import Foundation

/// Error thrown when a bundled license resource is missing.
public enum LicenseRepositoryError: Error, Equatable {
    case missingResource(String)
}

/// Parsed entry from third-party license metadata / index.
public struct ThirdPartyLicenseEntry: Equatable, Sendable {
    public let libraryName: String
    public let licenseContent: String

    public init(libraryName: String, licenseContent: String) {
        self.libraryName = libraryName
        self.licenseContent = licenseContent
    }
}

/// Pure parser and lookup engine for bundled third-party license metadata.
public struct LicenseMetadataParser: Sendable {
    /// Known license URLs mapped to bundled raw resource identifiers.
    public static let knownLicenseURLs: [String: String] = [
        "http://www.apache.org/licenses/LICENSE-2.0.txt": "license_apache_2_0",
        "https://www.apache.org/licenses/LICENSE-2.0.txt": "license_apache_2_0",
        "https://opensource.org/licenses/BSD-3-Clause": "license_bsd_3_clause",
        "https://www.gnu.org/licenses/lgpl+gpl-3.0.txt": "license_lgpl_gpl_3_0",
    ]

    /// Manual library name to resource mapping (including Material Symbols).
    public static let manualLibraryResources: [String: String] = [
        "Material Symbols": "license_apache_2_0",
    ]

    public init() {}

    /// Parses `offset:length libraryName` lines into structured metadata records.
    public func parseMetadata(_ text: String) -> [(name: String, offset: Int, length: Int)] {
        var results: [(name: String, offset: Int, length: Int)] = []
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2 else { continue }
            let rangeParts = parts[0].split(separator: ":", maxSplits: 1)
            guard rangeParts.count == 2,
                  let offset = Int(rangeParts[0]),
                  let length = Int(rangeParts[1]) else { continue }
            results.append((name: String(parts[1]), offset: offset, length: length))
        }
        return results
    }

    /// Extracts a license text slice from `licensesBlob` given `offset` and `length`.
    public func parseLicense(offset: Int, length: Int, from data: Data) -> String {
        guard offset >= 0, length >= 0, offset + length <= data.count else {
            return ""
        }
        let slice = data.subdata(in: offset..<(offset + length))
        return String(data: slice, encoding: .utf8) ?? ""
    }

    /// Resolves an entry's license text from a combination of metadata, license blob, and resource loader.
    public func resolveThirdPartyLicense(
        libraryName: String,
        metadata: [(name: String, offset: Int, length: Int)],
        licenseBlob: Data,
        resourceLoader: (String) -> String?
    ) -> String {
        if let manualResource = Self.manualLibraryResources[libraryName],
           let content = resourceLoader(manualResource) {
            return content
        }
        guard let record = metadata.first(where: { $0.name == libraryName }) else {
            return ""
        }
        let rawContent = parseLicense(offset: record.offset, length: record.length, from: licenseBlob)
        if let resourceName = Self.knownLicenseURLs[rawContent],
           let bundled = resourceLoader(resourceName) {
            return bundled
        }
        return rawContent
    }
}

/// Internal token used to locate the bundle hosting CompassCore when called from test bundles.
private final class LicenseBundleToken {}

/// High-level license accessor mirroring upstream `LicenseRepository`.
public final class LicenseRepository {
    private let resourceLoader: (String) -> String?
    private let parser: LicenseMetadataParser

    /// Creates a repository backed by a custom resource loader (useful for unit tests).
    public init(
        parser: LicenseMetadataParser = LicenseMetadataParser(),
        resourceLoader: @escaping (String) -> String?
    ) {
        self.parser = parser
        self.resourceLoader = resourceLoader
    }

    /// Creates a repository loading `.txt` files from the app bundle (or host test bundle).
    public static func bundled(in bundle: Bundle = .main) -> LicenseRepository {
        let fallbackBundle = Bundle(for: LicenseBundleToken.self)
        return LicenseRepository { resourceName in
            if let url = bundle.url(forResource: resourceName, withExtension: "txt"),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                return text
            }
            if let url = bundle.url(forResource: resourceName, withExtension: "txt", subdirectory: "Raw"),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                return text
            }
            if let url = fallbackBundle.url(forResource: resourceName, withExtension: "txt"),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                return text
            }
            if let url = fallbackBundle.url(forResource: resourceName, withExtension: "txt", subdirectory: "Raw"),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                return text
            }
            return nil
        }
    }

    /// Returns the main application license text (GNU GPL v3).
    public func getAppLicenseContent() -> String {
        resourceLoader("license_gpl_3_0") ?? ""
    }

    /// Returns the sorted list of third-party library names including manual entries.
    public func getThirdPartyLibraryNames() -> [String] {
        let metadataText = resourceLoader("third_party_license_metadata") ?? ""
        let metadataNames = parser.parseMetadata(metadataText).map(\.name)
        let combined = Set(metadataNames).union(LicenseMetadataParser.manualLibraryResources.keys)
        return combined.sorted()
    }

    /// Returns the resolved license text for `libraryName`.
    public func getThirdPartyLicenseContent(libraryName: String) -> String {
        let metadataText = resourceLoader("third_party_license_metadata") ?? ""
        let metadata = parser.parseMetadata(metadataText)
        let blobString = resourceLoader("third_party_licenses") ?? ""
        let blobData = Data(blobString.utf8)
        return parser.resolveThirdPartyLicense(
            libraryName: libraryName,
            metadata: metadata,
            licenseBlob: blobData,
            resourceLoader: resourceLoader
        )
    }

    /// Built-in list of third-party components corresponding to upstream Android dependencies
    /// plus manual entries, with their license texts loaded from bundled resources.
    public static let builtInThirdPartyIndexEntries: [(name: String, licenseResource: String)] = [
        ("AndroidX Compose UI / Material 3", "license_apache_2_0"),
        ("AndroidX DataStore", "license_apache_2_0"),
        ("AndroidX Lifecycle & Activity", "license_apache_2_0"),
        ("Dagger / Hilt", "license_apache_2_0"),
        ("Google Play Services OSS Licenses Parser", "license_apache_2_0"),
        ("Guava", "license_apache_2_0"),
        ("Kotlin Standard Library & Coroutines", "license_apache_2_0"),
        ("Material Symbols", "license_apache_2_0"),
        ("OSS Licenses Parser", "license_apache_2_0"),
        ("World Magnetic Model (NOAA / BGS)", "license_bsd_3_clause"),
    ]

    /// Returns the names from the built-in third-party component index sorted alphabetically.
    public func getBundledThirdPartyLibraryNames() -> [String] {
        var names = Set(Self.builtInThirdPartyIndexEntries.map(\.name))
        names.formUnion(getThirdPartyLibraryNames())
        return names.sorted()
    }

    /// Returns license content for either a metadata-parsed library or a built-in index entry.
    public func getBundledThirdPartyLicenseContent(libraryName: String) -> String {
        if let indexed = Self.builtInThirdPartyIndexEntries.first(where: { $0.name == libraryName }),
           let content = resourceLoader(indexed.licenseResource) {
            return content
        }
        return getThirdPartyLicenseContent(libraryName: libraryName)
    }
}
