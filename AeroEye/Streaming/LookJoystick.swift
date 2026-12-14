//
//  LookJoystick.swift
//  AeroEye
//
//  On-screen look control. Dragging the knob away from the centre continuously
//  rotates the 360° camera in that direction; releasing springs it back.
//  Styled as a dark instrument puck with bearing ticks and a cobalt trim.
//

import SwiftUI

struct LookJoystick: View {
    /// Normalised vector, x is right and y is down, each in -1...1.
    var onChange: (CGSize) -> Void

    @State private var knobOffset: CGSize = .zero
    @State private var isDragging = false

    private let diameter: CGFloat = 118
    private let knobDiameter: CGFloat = 50

    private var travelRadius: CGFloat {
        (diameter - knobDiameter) / 2 - 3
    }

    var body: some View {
        ZStack {
            base
            bearingTicks
            innerRing
            knob
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .gesture(dragGesture)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Look control")
        .accessibilityHint("Drag to move the camera view")
    }

    // MARK: - Pieces

    private var base: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color(hex: 0x1A1C15).opacity(0.92),
                        Color(hex: 0x080906).opacity(0.88)
                    ],
                    center: .center,
                    startRadius: 4,
                    endRadius: diameter * 0.62
                )
            )
            .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 8)
    }

    private var bearingTicks: some View {
        ZStack {
            ForEach(0..<32, id: \.self) { index in
                let major = index % 8 == 0
                Capsule()
                    .fill(major ? Color.white.opacity(0.5) : Color.white.opacity(0.22))
                    .frame(width: major ? 1.5 : 1, height: major ? 7 : 4)
                    .offset(y: -(diameter / 2 - 7))
                    .rotationEffect(.degrees(Double(index) / 32 * 360))
            }
        }
    }

    private var innerRing: some View {
        Circle()
            .strokeBorder(
                Color.white.opacity(0.14),
                style: StrokeStyle(lineWidth: 1, dash: [2, 4])
            )
            .padding(22)
    }

    private var knob: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color(hex: 0xF5F4ED),
                        Color(hex: 0xC9C8BC)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: knobDiameter, height: knobDiameter)
            .overlay(
                Circle()
                    .stroke(isDragging ? AeroTheme.accentBright : Color.black.opacity(0.25),
                            lineWidth: isDragging ? 2 : 1)
            )
            .overlay(
                Image(systemName: "circle.fill")
                    .font(.system(size: 4))
                    .foregroundColor(AeroTheme.ink.opacity(0.6))
            )
            .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 3)
            .offset(knobOffset)
            .scaleEffect(isDragging ? 1.05 : 1)
    }

    // MARK: - Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                }

                let half = diameter / 2
                var offset = CGSize(
                    width: value.location.x - half,
                    height: value.location.y - half
                )

                let distance = sqrt(offset.width * offset.width + offset.height * offset.height)
                if distance > travelRadius, distance > 0 {
                    let scale = travelRadius / distance
                    offset.width *= scale
                    offset.height *= scale
                }

                knobOffset = offset
                onChange(CGSize(width: offset.width / travelRadius,
                                height: offset.height / travelRadius))
            }
            .onEnded { _ in
                isDragging = false
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
                    knobOffset = .zero
                }
                onChange(.zero)
            }
    }
}

struct LookJoystick_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black
            LookJoystick { _ in }
        }
        .frame(width: 240, height: 240)
    }
}
