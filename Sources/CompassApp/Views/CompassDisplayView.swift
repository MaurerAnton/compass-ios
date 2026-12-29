// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassDisplay.kt & CompassHaptics.kt

import SwiftUI
import UIKit
import CompassCore

/// Picks the compass visualization matching device orientation and crossfades between them.
public struct CompassDisplayView: View {
    public let reading: CompassReading
    public let hapticFeedbackEnabled: Bool

    @Environment(\.compassPalette) private var palette
    @State private var frozenRoseAzimuth: Azimuth = .init(0)
    @State private var regimeSettling: Bool = false
    @State private var hapticTracker = CompassHapticTracker()
    @State private var settleTask: Task<Void, Never>?

    private static let regimeCrossfadeSeconds: Double = 0.25

    public init(reading: CompassReading, hapticFeedbackEnabled: Bool) {
        self.reading = reading
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
    }

    public var body: some View {
        ZStack {
            switch reading.regime {
            case .rose:
                CompassRoseView(azimuth: reading.azimuth)
                    .transition(.opacity)
            case .sighting:
                CompassStripView(bearing: reading.sightingBearing)
                    .transition(.opacity)
            case .hint:
                HoldLevelHintView(frozenAzimuth: frozenRoseAzimuth)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: Self.regimeCrossfadeSeconds), value: reading.regime)
        .onAppear {
            if reading.regime != .hint {
                frozenRoseAzimuth = reading.azimuth
            }
        }
        .onChange(of: reading.regime) { newRegime in
            if newRegime != .hint {
                frozenRoseAzimuth = reading.azimuth
            }
            beginRegimeSettlingWindow()
        }
        .onChange(of: reading.azimuth) { _ in
            if reading.regime != .hint {
                frozenRoseAzimuth = reading.azimuth
            }
            updateHaptics()
        }
        .onChange(of: reading.sightingBearing) { _ in
            updateHaptics()
        }
        .onChange(of: hapticFeedbackEnabled) { _ in
            updateHaptics()
        }
        .onDisappear {
            settleTask?.cancel()
            hapticTracker.reset()
        }
    }

    private func beginRegimeSettlingWindow() {
        settleTask?.cancel()
        regimeSettling = true
        hapticTracker.reset()
        settleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.regimeCrossfadeSeconds * 1_000_000_000))
            if !Task.isCancelled {
                regimeSettling = false
                hapticTracker.reset()
                updateHaptics()
            }
        }
    }

    private func updateHaptics() {
        let hapticBearing: Azimuth
        switch reading.regime {
        case .rose:
            hapticBearing = reading.azimuth
        case .sighting:
            hapticBearing = reading.sightingBearing
        case .hint:
            hapticBearing = reading.azimuth
        }
        let active = hapticFeedbackEnabled && reading.reliable && !regimeSettling && reading.regime != .hint
        let shouldFire = hapticTracker.update(enabled: active, bearing: hapticBearing)
        if shouldFire {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

/// Face-down "hold level" hint showing a dimmed frozen compass rose and guidance text.
private struct HoldLevelHintView: View {
    let frozenAzimuth: Azimuth
    @Environment(\.compassPalette) private var palette

    var body: some View {
        ZStack {
            CompassRoseView(azimuth: frozenAzimuth)
                .opacity(0.28)
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Image(systemName: "location.north.circle")
                    .font(.system(size: 34, weight: .regular))
                    .foregroundColor(palette.onSurface)
                Text("Hold your phone level")
                    .font(.headline.weight(.semibold))
                    .foregroundColor(palette.onSurface)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 16)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(AppTestIdentifiers.holdLevelHint)
        }
    }
}
