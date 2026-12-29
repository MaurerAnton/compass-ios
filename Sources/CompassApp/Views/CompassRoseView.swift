// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - CompassRose.kt

import SwiftUI
import CompassCore

/// Vector compass rose rendered on a Canvas with fixed heading indicator and center text,
/// matching upstream `CompassRose.kt` geometry, ticks, degree labels, and cardinal abbreviations.
public struct CompassRoseView: View {
    public let azimuth: Azimuth
    @Environment(\.compassPalette) private var palette

    public init(azimuth: Azimuth) {
        self.azimuth = azimuth
    }

    public var body: some View {
        Canvas { context, size in
            let canvasSize = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let metrics = CompassRoseMetrics(canvasSize: canvasSize, center: center)

            drawFixedOverlay(context: &context, metrics: metrics)
            drawRotatingRose(context: &context, metrics: metrics)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(AppTestIdentifiers.compassRose)
        .accessibilityLabel("Compass rose")
        .accessibilityValue("\(azimuth.cardinalDirection.label), \(azimuth.roundedDegrees)°")
    }

    private func drawFixedOverlay(context: inout GraphicsContext, metrics: CompassRoseMetrics) {
        // Heading indicator triangle + stem
        let triangleTipY = metrics.center.y - metrics.canvasSize * 0.49
        let triangleBaseY = metrics.center.y - metrics.outerRadius * 1.14 - metrics.canvasSize * 0.02
        let triangleHalfWidth = metrics.canvasSize * 0.03

        var indicatorPath = Path()
        indicatorPath.move(to: CGPoint(x: metrics.center.x, y: triangleTipY))
        indicatorPath.addLine(to: CGPoint(x: metrics.center.x - triangleHalfWidth, y: triangleBaseY))
        indicatorPath.addLine(to: CGPoint(x: metrics.center.x + triangleHalfWidth, y: triangleBaseY))
        indicatorPath.closeSubpath()
        context.fill(indicatorPath, with: .color(palette.primary))

        var stemPath = Path()
        stemPath.move(to: CGPoint(x: metrics.center.x, y: triangleBaseY))
        stemPath.addLine(to: CGPoint(x: metrics.center.x, y: metrics.center.y - metrics.outerRadius))
        context.stroke(
            stemPath,
            with: .color(palette.primary),
            style: StrokeStyle(lineWidth: metrics.canvasSize * 0.017, lineCap: .square)
        )

        // Center azimuth text + cardinal direction
        let azimuthText = "\(azimuth.roundedDegrees)°"
        let cardinalText = azimuth.cardinalDirection.label

        let azimuthFontSize = max(14, metrics.canvasSize * 0.115)
        let cardinalBaseFontSize = max(10, metrics.canvasSize * 0.062)
        let cardinalFontSize = fittedCardinalFontSize(
            text: cardinalText,
            baseSize: cardinalBaseFontSize,
            azimuthFontSize: azimuthFontSize,
            metrics: metrics
        )

        let azimuthResolved = context.resolve(
            Text(azimuthText)
                .font(.system(size: azimuthFontSize, weight: .regular, design: .rounded))
                .foregroundColor(palette.onSurface)
        )
        let cardinalResolved = context.resolve(
            Text(cardinalText)
                .font(.system(size: cardinalFontSize, weight: .medium))
                .foregroundColor(palette.onSurface)
        )

        let azimuthSize = azimuthResolved.measure(in: CGSize(width: metrics.canvasSize, height: metrics.canvasSize))
        let cardinalSize = cardinalResolved.measure(in: CGSize(width: metrics.canvasSize, height: metrics.canvasSize))
        let totalHeight = azimuthSize.height + metrics.textGap + cardinalSize.height
        let topY = metrics.center.y - totalHeight / 2

        context.draw(
            azimuthResolved,
            at: CGPoint(x: metrics.center.x, y: topY + azimuthSize.height / 2),
            anchor: .center
        )
        context.draw(
            cardinalResolved,
            at: CGPoint(x: metrics.center.x, y: topY + azimuthSize.height + metrics.textGap + cardinalSize.height / 2),
            anchor: .center
        )
    }

    private func fittedCardinalFontSize(
        text: String,
        baseSize: CGFloat,
        azimuthFontSize: CGFloat,
        metrics: CompassRoseMetrics
    ) -> CGFloat {
        let clearRadius = metrics.cardinalRadius - baseSize * 0.7
        let azimuthHeight = azimuthFontSize * 1.2
        let textHeight = baseSize * 1.2
        let bottomY = (azimuthHeight + metrics.textGap + textHeight) / 2
        let radicand = max(0, clearRadius * clearRadius - bottomY * bottomY)
        let maxWidth = 2.0 * sqrt(radicand)
        let estimatedWidth = CGFloat(text.count) * baseSize * 0.62
        guard estimatedWidth > maxWidth, estimatedWidth > 0 else {
            return baseSize
        }
        let scale = max(0.4, maxWidth / estimatedWidth)
        return max(7, baseSize * scale)
    }

    private func drawRotatingRose(context: inout GraphicsContext, metrics: CompassRoseMetrics) {
        let azimuthDeg = CGFloat(azimuth.degrees)
        let degToRad = CGFloat.pi / 180.0

        // Tick marks every 2 degrees
        let highlightedStroke = metrics.canvasSize * 0.010
        let smallStroke = metrics.canvasSize * 0.003

        for degree in stride(from: 0, to: 360, by: 2) {
            let renderedAngleDeg = CGFloat(degree) - azimuthDeg
            let angleRad = renderedAngleDeg * degToRad
            let sinA = sin(angleRad)
            let cosA = cos(angleRad)

            let isMajor = degree % 30 == 0
            let tickLength = metrics.outerRadius * (isMajor ? 0.14 : 0.08)
            let strokeWidth = isMajor ? highlightedStroke : smallStroke

            let tickColor: Color
            if degree == 0 {
                tickColor = palette.error
            } else if isMajor {
                tickColor = palette.onSurface
            } else {
                tickColor = palette.onSurface.opacity(0.9)
            }

            let inner = CGPoint(
                x: metrics.center.x + metrics.outerRadius * sinA,
                y: metrics.center.y - metrics.outerRadius * cosA
            )
            let outer = CGPoint(
                x: metrics.center.x + (metrics.outerRadius + tickLength) * sinA,
                y: metrics.center.y - (metrics.outerRadius + tickLength) * cosA
            )

            var path = Path()
            path.move(to: inner)
            path.addLine(to: outer)
            context.stroke(
                path,
                with: .color(tickColor),
                style: StrokeStyle(lineWidth: strokeWidth, lineCap: .square)
            )
        }

        // Degree labels every 30 degrees
        let degreeFontSize = max(8, metrics.canvasSize * 0.028)
        for degree in stride(from: 0, to: 360, by: 30) {
            let labelColor = (degree == 0) ? palette.error : palette.onSurface
            let resolved = context.resolve(
                Text("\(degree)")
                    .font(.system(size: degreeFontSize, weight: .regular))
                    .foregroundColor(labelColor)
            )
            let renderedAngleDeg = CGFloat(degree) - azimuthDeg
            let angleRad = renderedAngleDeg * degToRad
            let tx = metrics.center.x + metrics.labelRadius * sin(angleRad)
            let ty = metrics.center.y - metrics.labelRadius * cos(angleRad)
            context.draw(resolved, at: CGPoint(x: tx, y: ty), anchor: .center)
        }

        // Cardinal abbreviations N, E, S, W
        let cardinalFontSize = max(11, metrics.canvasSize * 0.055)
        let cardinals: [(Int, String)] = [
            (0, "N"),
            (90, "E"),
            (180, "S"),
            (270, "W"),
        ]
        for (degree, abbreviation) in cardinals {
            let labelColor = (degree == 0) ? palette.error : palette.onSurface
            let resolved = context.resolve(
                Text(abbreviation)
                    .font(.system(size: cardinalFontSize, weight: .bold))
                    .foregroundColor(labelColor)
            )
            let renderedAngleDeg = CGFloat(degree) - azimuthDeg
            let angleRad = renderedAngleDeg * degToRad
            let tx = metrics.center.x + metrics.cardinalRadius * sin(angleRad)
            let ty = metrics.center.y - metrics.cardinalRadius * cos(angleRad)
            context.draw(resolved, at: CGPoint(x: tx, y: ty), anchor: .center)
        }
    }
}

private struct CompassRoseMetrics {
    let canvasSize: CGFloat
    let center: CGPoint

    var outerRadius: CGFloat { canvasSize * 0.36 }
    var labelRadius: CGFloat { canvasSize * 0.46 }
    var cardinalRadius: CGFloat { outerRadius * 0.82 }
    var highlightedTickStroke: CGFloat { canvasSize * 0.010 }
    var smallTickStroke: CGFloat { canvasSize * 0.003 }
    var textGap: CGFloat { canvasSize * 0.012 }
}
