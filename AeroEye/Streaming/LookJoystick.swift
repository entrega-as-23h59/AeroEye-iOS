//
//  LookJoystick.swift
//  AeroEye
//
//  On-screen look control. Dragging the knob away from the centre continuously
//  rotates the 360° camera in that direction; releasing springs it back.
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
            rings
            directionMarks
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
                        Color(red: 0.09, green: 0.13, blue: 0.24).opacity(0.82),
                        Color(red: 0.02, green: 0.04, blue: 0.09).opacity(0.72)
                    ],
                    center: .center,
                    startRadius: 4,
                    endRadius: diameter * 0.6
                )
            )
            .overlay(
                Circle()
                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
    }

    private var rings: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8)
                .padding(17)

            Circle()
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
                .padding(6)
        }
    }

    private var directionMarks: some View {
        ZStack {
            Image(systemName: "chevron.up")
                .offset(y: -40)
            Image(systemName: "chevron.down")
                .offset(y: 40)
            Image(systemName: "chevron.left")
                .offset(x: -40)
            Image(systemName: "chevron.right")
                .offset(x: 40)
        }
        .font(.system(size: 8, weight: .bold))
        .foregroundColor(Color.white.opacity(0.42))
    }

    private var knob: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.96),
                        Color(red: 0.78, green: 0.85, blue: 0.97)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: knobDiameter, height: knobDiameter)
            .overlay(
                Circle()
                    .stroke(Color(red: 0.13, green: 0.23, blue: 0.47).opacity(0.28),
                            lineWidth: 1)
            )
            .overlay(
                Image(systemName: "circle.fill")
                    .font(.system(size: 5))
                    .foregroundColor(AeroTheme.navy.opacity(0.35))
            )
            .shadow(color: Color.black.opacity(0.32), radius: 6, x: 0, y: 3)
            .offset(knobOffset)
            .scaleEffect(isDragging ? 1.06 : 1)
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
