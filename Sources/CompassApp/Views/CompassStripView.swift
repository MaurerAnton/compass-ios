// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassStrip.kt

import SwiftUI
import CompassCore

/// Sighting compass: horizontal scrolling ruler under a fixed reticle showing where the
/// phone's back points. Shown when the phone is held roughly upright.
public struct CompassStripView: View {
    public let bearing: Azimuth
    @Environment(\.compassPalette) private var palette

    /// Degrees of heading visible across the full width of the strip.
    private static let visibleSpanDegrees: Float = 90.0

    public init(bearing: Azimuth) {
        self.bearing = bearing
    }

    public var body: some View {
        VStack(spacing: 6) {
            Canvas { context, size in
                drawRuler(context: &context, size: size)
                drawReticle(context: &context, size: size)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 112)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            Text("\(bearing.roundedDegrees)°")
                .font(.system(size: 38, weight: .regular, design: .rounded))
                .foregroundColor(palette.onSurface)
            Text(bearing.cardinalDirection.label)
                .font(.title3.weight(.medium))
                .foregroundColor(palette.onSurface)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(AppTestIdentifiers.compassStrip)
        .accessibilityLabel("Sighting compass")
        .accessibilityValue("\(bearing.cardinalDirection.label), \(bearing.roundedDegrees)°")
    }

    private func drawRuler(context: inout GraphicsContext, size: CGSize) {
        let centerX = size.width / 2
        let baselineY = size.height * 0.72
        let pixelsPerDegree = size.width / CGFloat(Self.visibleSpanDegrees)
        let halfSpan = Self.visibleSpanDegrees / 2 + 4

        let cardinalLabels: [Int: String] = [0: "N", 90: "E", 180: "S", 270: "W"]
        let degreeFontSize = max(10, size.height * 0.17)
        let cardinalFontSize = max(11, size.height * 0.19)

        for degree in stride(from: 0, to: 360, by: 2) {
            let delta = MathUtils.signedDelta(Float(degree) - bearing.degrees)
            if abs(delta) > halfSpan { continue }

            let x = centerX + CGFloat(delta) * pixelsPerDegree
            let major = degree % 30 == 0
            let tickLength = major ? size.height * 0.22 : size.height * 0.11
            let color: Color
            if degree == 0 {
                color = palette.error
            } else if major {
                color = palette.onSurface
            } else {
                color = palette.onSurface.opacity(0.6)
            }

            var tick = Path()
            tick.move(to: CGPoint(x: x, y: baselineY))
            tick.addLine(to: CGPoint(x: x, y: baselineY - tickLength))
            context.stroke(
                tick,
                with: .color(color),
                style: StrokeStyle(lineWidth: major ? size.height * 0.02 : size.height * 0.008, lineCap: .round)
            )

            if major {
                let cardinal = cardinalLabels[degree]
                let text = cardinal ?? "\(degree)"
                let resolved: GraphicsContext.ResolvedText
                if degree == 0 {
                    resolved = context.resolve(
                        Text(text)
                            .font(.system(size: cardinalFontSize, weight: .bold))
                            .foregroundColor(palette.error)
                    )
                } else if cardinal != nil {
                    resolved = context.resolve(
                        Text(text)
                            .font(.system(size: cardinalFontSize, weight: .bold))
                            .foregroundColor(palette.onSurface)
                    )
                } else {
                    resolved = context.resolve(
                        Text(text)
                            .font(.system(size: degreeFontSize, weight: .medium))
                            .foregroundColor(palette.onSurface)
                    )
                }
                context.draw(
                    resolved,
                    at: CGPoint(x: x, y: baselineY + size.height * 0.06),
                    anchor: .top
                )
            }
        }

        var baseline = Path()
        baseline.move(to: CGPoint(x: 0, y: baselineY))
        baseline.addLine(to: CGPoint(x: size.width, y: baselineY))
        context.stroke(
            baseline,
            with: .color(palette.onSurface.opacity(0.4)),
            style: StrokeStyle(lineWidth: size.height * 0.006)
        )
    }

    private func drawReticle(context: inout GraphicsContext, size: CGSize) {
        let centerX = size.width / 2
        let baselineY = size.height * 0.72
        let apexY = size.height * 0.22
        let baseY = size.height * 0.32
        let halfWidth = size.height * 0.06

        var arrow = Path()
        arrow.move(to: CGPoint(x: centerX, y: apexY))
        arrow.addLine(to: CGPoint(x: centerX - halfWidth, y: baseY))
        arrow.addLine(to: CGPoint(x: centerX + halfWidth, y: baseY))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(palette.primary))

        var stem = Path()
        stem.move(to: CGPoint(x: centerX, y: baseY))
        stem.addLine(to: CGPoint(x: centerX, y: baselineY))
        context.stroke(
            stem,
            with: .color(palette.primary),
            style: StrokeStyle(lineWidth: size.height * 0.02, lineCap: .round)
        )
    }
}
