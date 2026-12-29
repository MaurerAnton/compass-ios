// SPDX-License-Identifier: GPL-3.0-only
// Ported from Kr0oked/Compass (commit 70596a8) - SensorStatusDialog.kt

import SwiftUI
import CompassCore

/// Modal dialog displaying current sensor accuracy, measured & expected magnetic field
/// strength, figure-eight calibration guidance, and a vector calibration diagram.
public struct SensorStatusDialogView: View {
    public let sensorAccuracy: SensorAccuracy
    public let magneticFieldStrength: Float?
    public let expectedMagneticFieldStrength: Float?
    public let onDismiss: () -> Void

    @Environment(\.compassPalette) private var palette

    public init(
        sensorAccuracy: SensorAccuracy,
        magneticFieldStrength: Float?,
        expectedMagneticFieldStrength: Float?,
        onDismiss: @escaping () -> Void
    ) {
        self.sensorAccuracy = sensorAccuracy
        self.magneticFieldStrength = magneticFieldStrength
        self.expectedMagneticFieldStrength = expectedMagneticFieldStrength
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Sensor status")
                .font(.title2.weight(.semibold))
                .foregroundColor(palette.onSurface)
                .padding(.bottom, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        SensorAccuracyIcon(accuracy: sensorAccuracy, size: 24)
                            .foregroundColor(sensorAccuracy.isWarning ? palette.error : palette.onSurface)
                        Text(sensorAccuracy.label)
                            .font(.headline.weight(.semibold))
                            .foregroundColor(palette.onSurface)
                            .accessibilityIdentifier(AppTestIdentifiers.sensorAccuracyText)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Magnetic field: \(measuredFieldText)")
                            .font(.body)
                            .foregroundColor(palette.onSurface)

                        if let expected = expectedMagneticFieldStrength {
                            Text("Expected here: \(MathUtils.formatMagneticFieldStrength(expected))")
                                .font(.body)
                                .foregroundColor(palette.onSurface)
                        }
                    }

                    Text("Rotate your device in a figure-eight motion to improve sensor accuracy.")
                        .font(.body)
                        .foregroundColor(palette.onSurface)

                    CalibrationFigureEightView()
                        .frame(maxWidth: .infinity)
                        .frame(height: 100)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxHeight: 320)

            HStack {
                Spacer()
                Button(action: onDismiss) {
                    Text("OK")
                        .font(.body.weight(.semibold))
                        .foregroundColor(palette.primary)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .accessibilityIdentifier(AppTestIdentifiers.sensorStatusOkButton)
            }
            .padding(.top, 12)
        }
        .padding(24)
        .frame(maxWidth: 380)
        .background(palette.surfaceContainerHigh)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.black.opacity(0.25), radius: 18, x: 0, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AppTestIdentifiers.sensorStatusDialog)
    }

    private var measuredFieldText: String {
        guard let measured = magneticFieldStrength else {
            return "—"
        }
        return MathUtils.formatMagneticFieldStrength(measured)
    }
}

/// Figure-eight calibration diagram drawn vectorially to match upstream `img_sensor_calibration_explanation.xml`.
public struct CalibrationFigureEightView: View {
    @Environment(\.compassPalette) private var palette

    public init() {}

    public var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let lobeWidth = min(size.width * 0.42, size.height * 1.1)
            let lobeHeight = size.height * 0.72

            // Horizontal figure-eight infinity loop in primary color
            let leftLobe = CGRect(
                x: center.x - lobeWidth,
                y: center.y - lobeHeight / 2,
                width: lobeWidth,
                height: lobeHeight
            )
            let rightLobe = CGRect(
                x: center.x,
                y: center.y - lobeHeight / 2,
                width: lobeWidth,
                height: lobeHeight
            )

            var loop = Path()
            loop.addEllipse(in: leftLobe)
            loop.addEllipse(in: rightLobe)

            context.stroke(
                loop,
                with: .color(palette.primary.opacity(0.75)),
                style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
            )

            // Arrow heads indicating motion along the figure-eight
            let arrowSize: CGFloat = 12
            let leftArrowCenter = CGPoint(x: center.x - lobeWidth * 0.82, y: center.y)
            var leftArrow = Path()
            leftArrow.move(to: CGPoint(x: leftArrowCenter.x - arrowSize * 0.4, y: leftArrowCenter.y - arrowSize * 0.55))
            leftArrow.addLine(to: CGPoint(x: leftArrowCenter.x + arrowSize * 0.5, y: leftArrowCenter.y))
            leftArrow.addLine(to: CGPoint(x: leftArrowCenter.x - arrowSize * 0.4, y: leftArrowCenter.y + arrowSize * 0.55))
            context.stroke(
                leftArrow,
                with: .color(palette.primary),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            )

            let rightArrowCenter = CGPoint(x: center.x + lobeWidth * 0.82, y: center.y)
            var rightArrow = Path()
            rightArrow.move(to: CGPoint(x: rightArrowCenter.x + arrowSize * 0.4, y: rightArrowCenter.y - arrowSize * 0.55))
            rightArrow.addLine(to: CGPoint(x: rightArrowCenter.x - arrowSize * 0.5, y: rightArrowCenter.y))
            rightArrow.addLine(to: CGPoint(x: rightArrowCenter.x + arrowSize * 0.4, y: rightArrowCenter.y + arrowSize * 0.55))
            context.stroke(
                rightArrow,
                with: .color(palette.primary),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            )

            // Stylized phone silhouette in center
            let phoneRect = CGRect(x: center.x - 9, y: center.y - 16, width: 18, height: 32)
            let phonePath = Path(roundedRect: phoneRect, cornerRadius: 4)
            context.fill(phonePath, with: .color(palette.primary))
            let screenRect = CGRect(x: center.x - 6.5, y: center.y - 12, width: 13, height: 21)
            let screenPath = Path(roundedRect: screenRect, cornerRadius: 1.5)
            context.fill(screenPath, with: .color(palette.surfaceContainer))
        }
    }
}

/// Recreates the upstream cellular-bar / no-data / off sensor accuracy icons.
public struct SensorAccuracyIcon: View {
    public let accuracy: SensorAccuracy
    public let size: CGFloat

    public init(accuracy: SensorAccuracy, size: CGFloat = 24) {
        self.accuracy = accuracy
        self.size = size
    }

    public var body: some View {
        Group {
            switch accuracy {
            case .high:
                barsIcon(filled: 4)
            case .medium:
                barsIcon(filled: 2)
            case .low:
                barsIcon(filled: 1)
            case .unreliable:
                barsIcon(filled: 0)
            case .noContact:
                Image(systemName: "cellularbars")
                    .font(.system(size: size * 0.82, weight: .semibold))
                    .overlay(
                        Rectangle()
                            .frame(width: size * 0.9, height: 2)
                            .rotationEffect(.degrees(-45))
                    )
            case .unknown:
                Image(systemName: "cellularbars")
                    .font(.system(size: size * 0.82, weight: .semibold))
                    .overlay(
                        Text("×")
                            .font(.system(size: size * 0.55, weight: .bold))
                            .offset(y: -size * 0.02)
                    )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func barsIcon(filled: Int) -> some View {
        HStack(alignment: .bottom, spacing: size * 0.08) {
            ForEach(0..<4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5)
                    .frame(width: size * 0.15, height: size * (0.30 + CGFloat(index) * 0.22))
                    .opacity(index < filled ? 1.0 : 0.28)
            }
        }
        .frame(width: size, height: size, alignment: .bottom)
    }
}
