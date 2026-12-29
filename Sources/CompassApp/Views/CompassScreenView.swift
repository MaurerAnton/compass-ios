// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassScreen.kt

import SwiftUI
import CompassCore

/// Main compass screen: top bar actions, compass display, corner overlays, keep-screen-on,
/// sensor status dialog, and error alert.
public struct CompassScreenView: View {
    @ObservedObject public var viewModel: CompassViewModel

    public var onSettingsClick: () -> Void
    public var onLocationReload: () -> Void

    @Environment(\.compassPalette) private var palette
    @State private var showSensorStatusDialog = false

    public init(
        viewModel: CompassViewModel,
        onSettingsClick: @escaping () -> Void = {},
        onLocationReload: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.onSettingsClick = onSettingsClick
        self.onLocationReload = onLocationReload
    }

    public var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                compassContent
            }

            if showSensorStatusDialog {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { showSensorStatusDialog = false }

                SensorStatusDialogView(
                    sensorAccuracy: viewModel.sensorAccuracy,
                    magneticFieldStrength: viewModel.magneticFieldStrength,
                    expectedMagneticFieldStrength: viewModel.expectedMagneticFieldStrength,
                    onDismiss: { showSensorStatusDialog = false }
                )
                .padding(24)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: viewModel.shouldAutoShowSensorStatusDialog) { shouldAutoShow in
            if shouldAutoShow {
                showSensorStatusDialog = true
                viewModel.onSensorStatusDialogAutoShown()
            }
        }
        .alert(
            "Error",
            isPresented: Binding(
                get: { viewModel.activeError != nil },
                set: { if !$0 { viewModel.clearActiveError() } }
            )
        ) {
            Button("OK") {
                viewModel.clearActiveError()
            }
            .accessibilityIdentifier(AppTestIdentifiers.errorDialogOkButton)
        } message: {
            if let error = viewModel.activeError {
                Text(error.formattedDialogMessage)
            }
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 4) {
            Text("Compass")
                .font(.title2.weight(.semibold))
                .foregroundColor(palette.onSurface)
                .accessibilityIdentifier(AppTestIdentifiers.topBarTitle)

            Spacer()

            // Orientation lock toggle
            Button {
                viewModel.setScreenOrientationLocked(!viewModel.screenOrientationLocked)
            } label: {
                Image(systemName: viewModel.screenOrientationLocked ? "lock.rotation" : "lock.rotation.open")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(palette.onSurface)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Lock screen rotation")
            .accessibilityValue(viewModel.screenOrientationLocked ? "On" : "Off")
            .accessibilityIdentifier(AppTestIdentifiers.orientationLockButton)

            // Sensor status button
            Button {
                showSensorStatusDialog = true
            } label: {
                SensorAccuracyIcon(accuracy: viewModel.sensorAccuracy, size: 22)
                    .foregroundColor(viewModel.sensorAccuracy.isWarning ? palette.error : palette.onSurface)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Sensor status")
            .accessibilityIdentifier(AppTestIdentifiers.sensorStatusButton)

            // Settings button
            Button(action: onSettingsClick) {
                Image(systemName: "gearshape")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(palette.onSurface)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier(AppTestIdentifiers.settingsButton)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(palette.background)
    }

    // MARK: - Main Compass Content

    private var compassContent: some View {
        ZStack {
            CompassDisplayView(
                reading: viewModel.compassReading,
                hapticFeedbackEnabled: viewModel.hapticFeedback
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom-start: True North toggle
            VStack {
                Spacer()
                HStack {
                    trueNorthToggleButton
                    Spacer()
                    if viewModel.trueNorth {
                        locationSection
                            .frame(maxWidth: 180)
                    }
                }
            }
            .padding(16)

            // Top-end: Magnetic field strength readout when enabled
            if viewModel.showMagneticFieldStrength {
                VStack {
                    HStack {
                        Spacer()
                        magneticFieldStrengthReadout
                    }
                    Spacer()
                }
                .padding(16)
            }
        }
    }

    private var trueNorthToggleButton: some View {
        Button {
            viewModel.setTrueNorth(!viewModel.trueNorth)
        } label: {
            HStack(spacing: 6) {
                if viewModel.trueNorth {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                }
                Text("True North")
                    .font(.subheadline.weight(.medium))
            }
            .foregroundColor(viewModel.trueNorth ? palette.onPrimary : palette.onSurfaceVariant)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(viewModel.trueNorth ? palette.primary : palette.surfaceVariant)
            )
        }
        .accessibilityLabel("True North")
        .accessibilityValue(viewModel.trueNorth ? "On" : "Off")
        .accessibilityAddTraits(viewModel.trueNorth ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(AppTestIdentifiers.trueNorthToggleButton)
    }

    @ViewBuilder
    private var locationSection: some View {
        switch viewModel.locationStatus {
        case .notPresent:
            VStack(alignment: .trailing, spacing: 8) {
                locationErrorBanner("Location unavailable. Showing magnetic north instead.")
                Button(action: onLocationReload) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Reload location")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundColor(palette.onSecondaryContainer)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(palette.secondaryContainer)
                    )
                }
                .accessibilityIdentifier(AppTestIdentifiers.locationReloadButton)
            }

        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                    .scaleEffect(0.85)
                Text("Waiting for location…")
                    .font(.caption)
                    .foregroundColor(palette.onSurfaceVariant)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier(AppTestIdentifiers.locationStatusText)
            }

        case .permissionDenied:
            locationErrorBanner("Location permission denied. Showing magnetic north instead.")

        case .present:
            EmptyView()
        }
    }

    private func locationErrorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundColor(palette.error)
            Text(message)
                .font(.caption)
                .foregroundColor(palette.error)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier(AppTestIdentifiers.locationStatusText)
        }
    }

    private var magneticFieldStrengthReadout: some View {
        HStack(spacing: 4) {
            Image(systemName: "sensor.tag.radiowaves.forward")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(palette.onSurfaceVariant)
            if let strength = viewModel.magneticFieldStrength {
                Text(MathUtils.formatMagneticFieldStrength(strength))
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(palette.onSurface)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(palette.surfaceContainer)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Magnetic field strength")
        .accessibilityValue(
            viewModel.magneticFieldStrength.map { MathUtils.formatMagneticFieldStrength($0) } ?? "—"
        )
        .accessibilityIdentifier(AppTestIdentifiers.magneticFieldStrength)
    }
}
