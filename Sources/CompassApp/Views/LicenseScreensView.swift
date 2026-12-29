// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - LicenseScreen.kt & ThirdPartyLicensesScreen.kt

import SwiftUI
import CompassCore

/// Full-screen scrollable license text viewer.
public struct LicenseScreenView: View {
    public let title: String
    public let licenseContent: String
    public let onBackClick: () -> Void

    @Environment(\.compassPalette) private var palette

    public init(title: String, licenseContent: String, onBackClick: @escaping () -> Void) {
        self.title = title
        self.licenseContent = licenseContent
        self.onBackClick = onBackClick
    }

    public var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button(action: onBackClick) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundColor(palette.onSurface)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Navigate back")
                    .accessibilityIdentifier(AppTestIdentifiers.navigateBackButton)

                    Text(title)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(palette.onSurface)
                        .lineLimit(1)
                        .accessibilityIdentifier(AppTestIdentifiers.licenseScreenTitle)

                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(palette.background)

                ScrollView {
                    Text(licenseContent)
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundColor(palette.onSurface)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .accessibilityIdentifier(AppTestIdentifiers.licenseScreenContent)
                }
            }
        }
    }
}

/// Scrollable list of third-party open-source libraries with navigation to each license text.
public struct ThirdPartyLicensesScreenView: View {
    public let libraryNames: [String]
    public let onBackClick: () -> Void
    public let onLibraryClick: (String) -> Void

    @Environment(\.compassPalette) private var palette

    public init(
        libraryNames: [String],
        onBackClick: @escaping () -> Void,
        onLibraryClick: @escaping (String) -> Void
    ) {
        self.libraryNames = libraryNames
        self.onBackClick = onBackClick
        self.onLibraryClick = onLibraryClick
    }

    public var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button(action: onBackClick) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundColor(palette.onSurface)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Navigate back")
                    .accessibilityIdentifier(AppTestIdentifiers.navigateBackButton)

                    Text("Third-party licenses")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(palette.onSurface)
                        .accessibilityIdentifier(AppTestIdentifiers.thirdPartyLicensesTitle)

                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(palette.background)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(libraryNames, id: \.self) { name in
                            Button {
                                onLibraryClick(name)
                            } label: {
                                HStack {
                                    Text(name)
                                        .font(.body)
                                        .foregroundColor(palette.onSurface)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(palette.onSurfaceVariant)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("third_party_item_\(name)")

                            Divider()
                                .background(palette.outlineVariant)
                                .padding(.leading, 16)
                        }
                    }
                    .accessibilityIdentifier(AppTestIdentifiers.thirdPartyLicensesList)
                }
            }
        }
    }
}
