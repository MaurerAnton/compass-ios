// SPDX-License-Identifier: GPL-3.0-only
// Material 3 teal palette ported from Color.kt and Theme.kt.

import SwiftUI

/// Semantic color tokens projected from the upstream Material 3 palette.
public struct CompassColorScheme {
    public let primary: Color
    public let onPrimary: Color
    public let primaryContainer: Color
    public let onPrimaryContainer: Color
    public let secondaryContainer: Color
    public let onSecondaryContainer: Color
    public let error: Color
    public let onError: Color
    public let background: Color
    public let onBackground: Color
    public let surface: Color
    public let onSurface: Color
    public let surfaceVariant: Color
    public let onSurfaceVariant: Color
    public let outlineVariant: Color
    public let surfaceContainer: Color
    public let surfaceContainerHigh: Color
    public let surfaceContainerLowest: Color
    public let inverseSurface: Color
    public let inverseOnSurface: Color

    public static let light = CompassColorScheme(
        primary: Color(hex: 0xFF006B5F),
        onPrimary: Color(hex: 0xFFFFFFFF),
        primaryContainer: Color(hex: 0xFF9EF2E3),
        onPrimaryContainer: Color(hex: 0xFF005047),
        secondaryContainer: Color(hex: 0xFFCCE8E2),
        onSecondaryContainer: Color(hex: 0xFF334B47),
        error: Color(hex: 0xFFBA1A1A),
        onError: Color(hex: 0xFFFFFFFF),
        background: Color(hex: 0xFFF4FBF8),
        onBackground: Color(hex: 0xFF171D1B),
        surface: Color(hex: 0xFFF4FBF8),
        onSurface: Color(hex: 0xFF171D1B),
        surfaceVariant: Color(hex: 0xFFDAE5E1),
        onSurfaceVariant: Color(hex: 0xFF3F4946),
        outlineVariant: Color(hex: 0xFFBEC9C5),
        surfaceContainer: Color(hex: 0xFFE9EFEC),
        surfaceContainerHigh: Color(hex: 0xFFE3EAE7),
        surfaceContainerLowest: Color(hex: 0xFFFFFFFF),
        inverseSurface: Color(hex: 0xFF2B3230),
        inverseOnSurface: Color(hex: 0xFFECF2EF)
    )

    public static let dark = CompassColorScheme(
        primary: Color(hex: 0xFF82D5C7),
        onPrimary: Color(hex: 0xFF003731),
        primaryContainer: Color(hex: 0xFF005047),
        onPrimaryContainer: Color(hex: 0xFF9EF2E3),
        secondaryContainer: Color(hex: 0xFF334B47),
        onSecondaryContainer: Color(hex: 0xFFCCE8E2),
        error: Color(hex: 0xFFFFB4AB),
        onError: Color(hex: 0xFF690005),
        background: Color(hex: 0xFF0E1513),
        onBackground: Color(hex: 0xFFDDE4E1),
        surface: Color(hex: 0xFF0E1513),
        onSurface: Color(hex: 0xFFDDE4E1),
        surfaceVariant: Color(hex: 0xFF3F4946),
        onSurfaceVariant: Color(hex: 0xFFBEC9C5),
        outlineVariant: Color(hex: 0xFF3F4946),
        surfaceContainer: Color(hex: 0xFF1A211F),
        surfaceContainerHigh: Color(hex: 0xFF252B2A),
        surfaceContainerLowest: Color(hex: 0xFF090F0E),
        inverseSurface: Color(hex: 0xFFDDE4E1),
        inverseOnSurface: Color(hex: 0xFF2B3230)
    )
}

private extension Color {
    init(hex: UInt32) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue)
    }
}

private struct CompassPaletteKey: EnvironmentKey {
    static let defaultValue: CompassColorScheme = .light
}

public extension EnvironmentValues {
    var compassPalette: CompassColorScheme {
        get { self[CompassPaletteKey.self] }
        set { self[CompassPaletteKey.self] = newValue }
    }
}
