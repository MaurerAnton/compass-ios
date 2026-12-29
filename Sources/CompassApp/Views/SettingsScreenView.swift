// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - SettingsScreen.kt

import SwiftUI
import CompassCore

/// Settings screen containing Compass, Display, and About sections with every upstream option.
public struct SettingsScreenView: View {
    @ObservedObject public var appViewModel: AppViewModel
    @ObservedObject public var compassViewModel: CompassViewModel

    public var onBackClick: () -> Void
    public var onLicenseClick: () -> Void
    public var onThirdPartyLicensesClick: () -> Void

    @Environment(\.compassPalette) private var palette
    @Environment(\.openURL) private var openURL
    @State private var showNightModeDialog = false

    public init(
        appViewModel: AppViewModel,
        compassViewModel: CompassViewModel,
        onBackClick: @escaping () -> Void,
        onLicenseClick: @escaping () -> Void,
        onThirdPartyLicensesClick: @escaping () -> Void
    ) {
        self.appViewModel = appViewModel
        self.compassViewModel = compassViewModel
        self.onBackClick = onBackClick
        self.onLicenseClick = onLicenseClick
        self.onThirdPartyLicensesClick = onThirdPartyLicensesClick
    }

    public var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // Compass section
                        sectionHeader(title: "Compass", systemImage: "location.north.circle")

                        switchRow(
                            title: "True North",
                            summary: "Corrects for magnetic declination using your location.",
                            isOn: Binding(
                                get: { compassViewModel.trueNorth },
                                set: { compassViewModel.setTrueNorth($0) }
                            ),
                            identifier: AppTestIdentifiers.settingsTrueNorthSwitch
                        )

                        switchRow(
                            title: "Haptic feedback",
                            summary: "Vibrates when the direction changes.",
                            isOn: Binding(
                                get: { compassViewModel.hapticFeedback },
                                set: { compassViewModel.setHapticFeedback($0) }
                            ),
                            identifier: AppTestIdentifiers.settingsHapticFeedbackSwitch
                        )

                        switchRow(
                            title: "Sighting mode",
                            summary: "Switches to a sighting strip when the phone is held upright.",
                            isOn: Binding(
                                get: { compassViewModel.sightingMode },
                                set: { compassViewModel.setSightingMode($0) }
                            ),
                            identifier: AppTestIdentifiers.settingsSightingModeSwitch
                        )

                        switchRow(
                            title: "Sensor accuracy warnings",
                            summary: "Automatically shows a warning when sensor accuracy drops.",
                            isOn: Binding(
                                get: { compassViewModel.autoShowSensorStatusDialogEnabled },
                                set: { compassViewModel.setAutoShowSensorStatusDialogEnabled($0) }
                            ),
                            identifier: AppTestIdentifiers.settingsSensorStatusWarningsSwitch
                        )

                        switchRow(
                            title: "Magnetic field strength",
                            summary: "Shows the strength of the magnetic field in microtesla (µT) on the compass screen.",
                            isOn: Binding(
                                get: { compassViewModel.showMagneticFieldStrength },
                                set: { compassViewModel.setShowMagneticFieldStrength($0) }
                            ),
                            identifier: AppTestIdentifiers.settingsMagneticFieldStrengthSwitch
                        )

                        Divider()
                            .background(palette.outlineVariant)
                            .padding(.vertical, 8)

                        // Display section
                        sectionHeader(title: "Display", systemImage: "rectangle.and.text.magnifyingglass")

                        clickableRow(
                            title: "Theme",
                            summary: appViewModel.nightMode.label,
                            identifier: AppTestIdentifiers.settingsNightModeRow
                        ) {
                            showNightModeDialog = true
                        }

                        Divider()
                            .background(palette.outlineVariant)
                            .padding(.vertical, 8)

                        // About section
                        sectionHeader(title: "About", systemImage: "questionmark.circle")

                        clickableRow(
                            title: "Author",
                            summary: "Philipp Bobek",
                            identifier: AppTestIdentifiers.settingsAuthorRow
                        ) {
                            if let url = URL(string: "mailto:philipp.bobek@mailbox.org") {
                                _ = openURL(url)
                            }
                        }

                        clickableRow(
                            title: "License",
                            summary: "GNU GPLv3",
                            identifier: AppTestIdentifiers.settingsLicenseRow,
                            action: onLicenseClick
                        )

                        clickableRow(
                            title: "Third-party licenses",
                            summary: "Licenses of the open-source libraries used in this app.",
                            identifier: AppTestIdentifiers.settingsThirdPartyLicensesRow,
                            action: onThirdPartyLicensesClick
                        )

                        clickableRow(
                            title: "Source code",
                            summary: "GitHub",
                            identifier: AppTestIdentifiers.settingsSourceCodeRow
                        ) {
                            if let url = URL(string: "https://github.com/Kr0oked/Compass") {
                                _ = openURL(url)
                            }
                        }

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Version")
                                    .font(.body)
                                    .foregroundColor(palette.onSurface)
                                Text(Self.appVersion)
                                    .font(.subheadline)
                                    .foregroundColor(palette.onSurfaceVariant)
                            }
                            Spacer()
                        }
                        .padding(.leading, 56)
                        .padding(.trailing, 16)
                        .padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier(AppTestIdentifiers.settingsVersionRow)
                    }
                    .padding(.bottom, 24)
                }
            }

            if showNightModeDialog {
                SingleChoiceDialogView(
                    title: "Theme",
                    entries: AppNightMode.allCases,
                    currentValue: appViewModel.nightMode.preferenceValue,
                    onValueSelected: { selected in
                        appViewModel.setNightMode(selected)
                        showNightModeDialog = false
                    },
                    onDismiss: {
                        showNightModeDialog = false
                    }
                )
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button(action: onBackClick) {
                Image(systemName: "arrow.left")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundColor(palette.onSurface)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Navigate back")
            .accessibilityIdentifier(AppTestIdentifiers.navigateBackButton)

            Text("Settings")
                .font(.title2.weight(.semibold))
                .foregroundColor(palette.onSurface)
                .accessibilityIdentifier(AppTestIdentifiers.settingsTitle)

            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(palette.background)
    }

    private func sectionHeader(title: String, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(palette.onSurfaceVariant)
                .frame(width: 24)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(palette.primary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private func switchRow(
        title: String,
        summary: String,
        isOn: Binding<Bool>,
        identifier: String
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundColor(palette.onSurface)
                Text(summary)
                    .font(.caption)
                    .foregroundColor(palette.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                isOn.wrappedValue.toggle()
            }

            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(palette.primary)
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier)
        }
        .padding(.leading, 56)
        .padding(.trailing, 16)
        .padding(.vertical, 10)
    }

    private func clickableRow(
        title: String,
        summary: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundColor(palette.onSurface)
                    Text(summary)
                        .font(.caption)
                        .foregroundColor(palette.onSurfaceVariant)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(.leading, 56)
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }
}
