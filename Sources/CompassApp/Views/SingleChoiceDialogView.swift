// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - SingleChoiceDialog.kt

import SwiftUI
import CompassCore

/// Single-choice radio dialog used for selecting theme (`AppNightMode`).
public struct SingleChoiceDialogView: View {
    public let title: String
    public let entries: [AppNightMode]
    public let currentValue: String
    public let onValueSelected: (AppNightMode) -> Void
    public let onDismiss: () -> Void

    @Environment(\.compassPalette) private var palette

    public init(
        title: String,
        entries: [AppNightMode],
        currentValue: String,
        onValueSelected: @escaping (AppNightMode) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.title = title
        self.entries = entries
        self.currentValue = currentValue
        self.onValueSelected = onValueSelected
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }

            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(palette.onSurface)
                    .padding(.bottom, 4)

                VStack(spacing: 0) {
                    ForEach(entries, id: \.self) { entry in
                        let selected = entry.preferenceValue == currentValue
                        Button {
                            onValueSelected(entry)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                    .font(.system(size: 20))
                                    .foregroundColor(selected ? palette.primary : palette.onSurfaceVariant)
                                Text(entry.label)
                                    .font(selected ? .body.weight(.semibold) : .body)
                                    .foregroundColor(palette.onSurface)
                                Spacer()
                            }
                            .padding(.vertical, 14)
                            .padding(.horizontal, 8)
                            .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier(Self.accessibilityIdentifier(for: entry))
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                    }
                }

                HStack {
                    Spacer()
                    Button("Cancel", action: onDismiss)
                        .font(.body.weight(.semibold))
                        .foregroundColor(palette.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .accessibilityIdentifier(AppTestIdentifiers.nightModeDialogCancelButton)
                }
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(palette.surfaceContainerHigh)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: Color.black.opacity(0.25), radius: 16, x: 0, y: 8)
        }
    }

    private static func accessibilityIdentifier(for mode: AppNightMode) -> String {
        switch mode {
        case .followSystem: return AppTestIdentifiers.nightModeOptionFollowSystem
        case .no: return AppTestIdentifiers.nightModeOptionLight
        case .yes: return AppTestIdentifiers.nightModeOptionDark
        }
    }
}
