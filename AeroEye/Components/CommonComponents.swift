//
//  CommonComponents.swift
//  AeroEye
//
//  Small reusable views that keep the screens visually consistent.
//

import SwiftUI

// MARK: - Button style

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Status pill

struct StatusPill: View {
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(tint).frame(width: 4, height: 4)
            Text(text).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(tint.opacity(0.1)))
    }
}

// MARK: - Stat tile (pill-style horizontal)

struct StatTile: View {
    let label: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle().fill(tint).frame(width: 5, height: 5)
                Text(label).font(.system(size: 11, weight: .medium))
                    .foregroundColor(Color(hex: 0x94A3B8)).lineLimit(1).minimumScaleFactor(0.85)
            }
            Text(value).font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(Color(hex: 0xF1F5F9)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.hex(0x101528)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.12), lineWidth: 0.75))
    }
}

// MARK: - Sparkline mini chart

struct Sparkline: View {
    let data: [Double]
    var tint: Color = Color(hex: 0x38BDF8)
    var showsFill: Bool = true

    var body: some View {
        GeometryReader { geo in
            let points = normalizedPoints(in: geo.size)
            ZStack {
                if showsFill {
                    Path { path in
                        guard let first = points.first, let last = points.last else { return }
                        path.move(to: CGPoint(x: first.x, y: geo.size.height))
                        path.addLine(to: first)
                        points.dropFirst().forEach { path.addLine(to: $0) }
                        path.addLine(to: CGPoint(x: last.x, y: geo.size.height))
                        path.closeSubpath()
                    }
                    .fill(LinearGradient(colors: [tint.opacity(0.15), tint.opacity(0.0)],
                                         startPoint: .top, endPoint: .bottom))
                }
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    points.dropFirst().forEach { path.addLine(to: $0) }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard data.count > 1, let minimum = data.min(), let maximum = data.max() else {
            return [CGPoint(x: 0, y: size.height / 2), CGPoint(x: size.width, y: size.height / 2)]
        }
        let range = maximum - minimum
        let stepX = size.width / CGFloat(data.count - 1)
        let inset: CGFloat = 2
        let usableHeight = max(size.height - (inset * 2), 1)
        return data.enumerated().map { index, value in
            let ratio = range == 0 ? 0.5 : (value - minimum) / range
            return CGPoint(x: CGFloat(index) * stepX, y: inset + (usableHeight * CGFloat(1 - ratio)))
        }
    }
}

// MARK: - Drone glyph icon

struct DroneGlyph: View {
    var color: Color = Color(hex: 0x38BDF8)
    var lineWidth: CGFloat = 1.6
    var size: CGFloat = 26

    var body: some View {
        let unit = size / 26
        let armLength = 15 * unit
        let rotorSize = 7 * unit
        let rotorOffset = 9.5 * unit
        ZStack {
            Capsule().fill(color).frame(width: armLength, height: lineWidth).rotationEffect(.degrees(45))
            Capsule().fill(color).frame(width: armLength, height: lineWidth).rotationEffect(.degrees(-45))
            ForEach(0..<4, id: \.self) { index in
                let angle = (Double(index) * .pi / 2) + (.pi / 4)
                Circle().stroke(color, lineWidth: lineWidth).frame(width: rotorSize, height: rotorSize)
                    .offset(x: CGFloat(cos(angle)) * rotorOffset, y: CGFloat(sin(angle)) * rotorOffset)
            }
            RoundedRectangle(cornerRadius: 2.5 * unit, style: .continuous).fill(color)
                .frame(width: 9 * unit, height: 7 * unit)
        }.frame(width: size, height: size)
    }
}

// MARK: - Blueprint grid pattern

struct BlueprintGrid: View {
    var spacing: CGFloat = 30

    var body: some View {
        Canvas { context, size in
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += spacing
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += spacing
            }
            context.stroke(path, with: .color(.white.opacity(0.06)), lineWidth: 0.5)
        }.allowsHitTesting(false)
    }
}

// MARK: - Viewfinder corners shape

struct ViewfinderCorners: Shape {
    var inset: CGFloat
    var length: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let minX = rect.minX + inset
        let maxX = rect.maxX - inset
        let maxY = rect.maxY - inset

        // Bottom left
        path.move(to: CGPoint(x: minX + length, y: maxY))
        path.addLine(to: CGPoint(x: minX, y: maxY))
        path.addLine(to: CGPoint(x: minX, y: maxY - length))

        // Bottom right
        path.move(to: CGPoint(x: maxX, y: maxY - length))
        path.addLine(to: CGPoint(x: maxX, y: maxY))
        path.addLine(to: CGPoint(x: maxX - length, y: maxY))

        return path
    }
}

// MARK: - Feature placeholder panel

struct FeaturePlaceholderPanel<Icon: View>: View {
    let status: String
    let statusTint: Color
    let title: String
    let message: String
    let badge: String
    let icon: Icon

    init(status: String, statusTint: Color, title: String, message: String, badge: String,
         @ViewBuilder icon: () -> Icon) {
        self.status = status; self.statusTint = statusTint; self.title = title
        self.message = message; self.badge = badge; self.icon = icon()
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x080C1A), Color(hex: 0x0F1A2E)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(hex: 0x38BDF8).opacity(0.1), Color.clear],
                          center: .center, startRadius: 10, endRadius: 250)
            BlueprintGrid()
            ViewfinderCorners(inset: 18, length: 26)
                .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            VStack(spacing: 16) {
                ZStack {
                    Circle().fill(Color.white.opacity(0.04)).frame(width: 80, height: 80)
                    icon.foregroundColor(.white.opacity(0.9))
                }
                VStack(spacing: 6) {
                    Text(title).font(.system(size: 18, weight: .semibold)).foregroundColor(.white)
                    Text(message).font(.system(size: 12)).foregroundColor(.white.opacity(0.5))
                        .multilineTextAlignment(.center).frame(maxWidth: 230).fixedSize(horizontal: false, vertical: true)
                }
                Text(badge).font(.system(size: 10, weight: .semibold)).tracking(1.2)
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }.padding(20)
        }
        .frame(height: 380)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            HStack(spacing: 5) {
                Circle().fill(statusTint).frame(width: 5, height: 5)
                Text(status).font(.system(size: 9.5, weight: .semibold)).tracking(1).foregroundColor(.white)
            }
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(Capsule().fill(Color.white.opacity(0.08)))
            .padding(16), alignment: .topLeading
        )
        .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 10)
    }
}
