//
//  CommonComponents.swift
//  AeroEye
//
//  Shared building blocks for the Daylight Instrument design language:
//  micro-labels, instrument dials, segmented meters and telemetry strips.
//

import SwiftUI

// MARK: - Button feedback

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Micro-label

/// Uppercase monospaced label used for every small piece of metadata.
struct AeroLabel: View {
    let text: String
    let size: CGFloat
    let color: Color

    init(_ text: String, size: CGFloat = 9, color: Color = AeroTheme.inkMuted) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: size, weight: .bold, design: .monospaced))
            .tracking(size * 0.16)
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
    }
}

// MARK: - Tag

/// Hairline-bordered tag. `filled` draws a cobalt block with canvas text.
struct MonoTag: View {
    let text: String
    let tint: Color
    let filled: Bool
    let size: CGFloat

    init(_ text: String, tint: Color = AeroTheme.ink, filled: Bool = false, size: CGFloat = 8.5) {
        self.text = text
        self.tint = tint
        self.filled = filled
        self.size = size
    }

    var body: some View {
        AeroLabel(text, size: size, color: filled ? AeroTheme.canvas : tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(filled ? AeroTheme.accent : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .stroke(filled ? Color.clear : tint.opacity(0.5), lineWidth: 1)
            )
    }
}

// MARK: - Hairline

struct Hairline: View {
    var color: Color = AeroTheme.rule

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: 1)
    }
}

// MARK: - Pulsing signal dot

struct SignalDot: View {
    var color: Color = AeroTheme.accent
    var size: CGFloat = 6

    @State private var expand = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.55), lineWidth: 1)
                .frame(width: size * 2.2, height: size * 2.2)
                .scaleEffect(expand ? 1 : 0.25)
                .opacity(expand ? 0 : 0.9)
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size * 2.2, height: size * 2.2)
        .onAppear {
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                expand = true
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Dot matrix background

struct DotGrid: View {
    var spacing: CGFloat = 26
    var color: Color = AeroTheme.ink.opacity(0.05)

    var body: some View {
        Canvas { context, size in
            var path = Path()
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    path.addEllipse(in: CGRect(x: x, y: y, width: 1.4, height: 1.4))
                    x += spacing
                }
                y += spacing
            }
            context.fill(path, with: .color(color))
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Corner brackets

struct BracketFrame: Shape {
    var inset: CGFloat = 12
    var length: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let x0 = rect.minX + inset
        let x1 = rect.maxX - inset
        let y0 = rect.minY + inset
        let y1 = rect.maxY - inset

        // Top left
        path.move(to: CGPoint(x: x0, y: y0 + length))
        path.addLine(to: CGPoint(x: x0, y: y0))
        path.addLine(to: CGPoint(x: x0 + length, y: y0))

        // Top right
        path.move(to: CGPoint(x: x1 - length, y: y0))
        path.addLine(to: CGPoint(x: x1, y: y0))
        path.addLine(to: CGPoint(x: x1, y: y0 + length))

        // Bottom right
        path.move(to: CGPoint(x: x1, y: y1 - length))
        path.addLine(to: CGPoint(x: x1, y: y1))
        path.addLine(to: CGPoint(x: x1 - length, y: y1))

        // Bottom left
        path.move(to: CGPoint(x: x0 + length, y: y1))
        path.addLine(to: CGPoint(x: x0, y: y1))
        path.addLine(to: CGPoint(x: x0, y: y1 - length))

        return path
    }
}

// MARK: - Tick strip

/// Decorative ruler. Every fifth tick is taller; accent ticks use the cobalt colour.
struct TickStrip: View {
    var count: Int = 48
    var height: CGFloat = 12
    var tint: Color = AeroTheme.ruleStrong
    var accentEvery: Int = 0
    var accent: Color = AeroTheme.accentDeep

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0..<count, id: \.self) { index in
                let isAccent = accentEvery > 0 && index % accentEvery == 0
                Rectangle()
                    .fill(isAccent ? accent : tint)
                    .frame(maxWidth: .infinity)
                    .frame(height: index % 5 == 0 ? height : height * 0.5)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Tick dial

/// Circular instrument gauge. The arc sweeps to `progress` on appear.
struct TickDial: View {
    var progress: Double
    var value: String
    var unit: String = "%"
    var caption: String
    var tint: Color = AeroTheme.ink
    var size: CGFloat = 116
    var ticks: Int = 44

    @State private var revealed: Double = 0

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        ZStack {
            ForEach(0..<ticks, id: \.self) { index in
                tick(at: index)
            }

            Circle()
                .trim(from: 0, to: CGFloat(revealed))
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(size * 0.105)

            endMarker

            VStack(spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(value)
                        .font(AeroType.number(size * 0.25))
                        .foregroundColor(AeroTheme.ink)
                    Text(unit)
                        .font(.system(size: size * 0.085, weight: .bold, design: .monospaced))
                        .foregroundColor(AeroTheme.inkMuted)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                AeroLabel(caption, size: 8, color: AeroTheme.inkMuted)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            revealed = 0
            withAnimation(.easeOut(duration: 1.0).delay(0.1)) {
                revealed = clamped
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption) \(value)\(unit)")
    }

    private func tick(at index: Int) -> some View {
        let major = index % 4 == 0
        return Capsule()
            .fill(AeroTheme.rule.opacity(0.95))
            .frame(width: major ? 1.6 : 1, height: major ? size * 0.05 : size * 0.028)
            .offset(y: -(size / 2 - size * 0.035))
            .rotationEffect(.degrees(Double(index) / Double(ticks) * 360))
    }

    private var endMarker: some View {
        let radius = (size / 2) - (size * 0.105)
        let angle = -Double.pi / 2 + clamped * 2 * Double.pi
        return Circle()
            .fill(tint)
            .frame(width: 5, height: 5)
            .offset(x: CGFloat(cos(angle)) * radius, y: CGFloat(sin(angle)) * radius)
            .opacity(revealed > 0.001 ? 1 : 0)
    }
}

// MARK: - Segmented meter

struct SegmentedMeter: View {
    var progress: Double
    var segments: Int = 16
    var tint: Color = AeroTheme.ink
    var height: CGFloat = 5

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<segments, id: \.self) { index in
                Rectangle()
                    .fill(Double(index) / Double(segments) < progress ? tint : AeroTheme.rule)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Telemetry bars

struct TelemetryBars: View {
    var values: [Double]
    var tint: Color = AeroTheme.ink
    var highlighted: Bool = true

    var body: some View {
        GeometryReader { geo in
            let minimum = values.min() ?? 0
            let maximum = values.max() ?? 1
            let range = max(maximum - minimum, 0.001)

            HStack(alignment: .bottom, spacing: 2) {
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    let ratio = 0.28 + 0.72 * (value - minimum) / range
                    Rectangle()
                        .fill(highlighted && index == values.count - 1 ? tint : tint.opacity(0.35))
                        .frame(maxWidth: .infinity)
                        .frame(height: max(2, geo.size.height * CGFloat(ratio)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Drone glyph

struct DroneGlyph: View {
    var color: Color = AeroTheme.ink
    var lineWidth: CGFloat = 1.2
    var size: CGFloat = 26

    var body: some View {
        let unit = size / 26
        let armLength = 15 * unit
        let rotorSize = 7 * unit
        let rotorOffset = 9.5 * unit
        return ZStack {
            Capsule().fill(color).frame(width: armLength, height: lineWidth).rotationEffect(.degrees(45))
            Capsule().fill(color).frame(width: armLength, height: lineWidth).rotationEffect(.degrees(-45))
            ForEach(0..<4, id: \.self) { index in
                let angle = (Double(index) * .pi / 2) + (.pi / 4)
                Circle().stroke(color, lineWidth: lineWidth).frame(width: rotorSize, height: rotorSize)
                    .offset(x: CGFloat(cos(angle)) * rotorOffset, y: CGFloat(sin(angle)) * rotorOffset)
            }
            RoundedRectangle(cornerRadius: 2.5 * unit, style: .continuous).fill(color)
                .frame(width: 9 * unit, height: 7 * unit)
        }
        .frame(width: size, height: size)
    }
}
