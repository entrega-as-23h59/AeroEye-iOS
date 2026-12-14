//
//  Theme.swift
//  AeroEye
//
//  "Daylight Instrument" design system.
//
//  A warm paper canvas, ink typography, hairline rules and a single
//  electric-cobalt signal colour. Data is presented like a flight-instrument
//  panel: monospaced numerals, tick scales and segmented meters.
//

import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum AeroTheme {
    // MARK: - Canvas

    /// Warm paper base.
    static let canvas = Color(hex: 0xEDECE4)
    /// Recessed paper used for expanded rows and quiet blocks.
    static let canvasSunken = Color(hex: 0xE2E1D7)
    /// Raised paper for panels and rows.
    static let surface = Color(hex: 0xF8F7F1)
    /// Brightest surface, used for the main instrument panel.
    static let surfaceHigh = Color(hex: 0xFCFBF5)
    /// Dark media backdrop for video and AR feeds.
    static let media = Color(hex: 0x0A0B08)

    // MARK: - Ink

    static let ink = Color(hex: 0x12140E)
    static let inkSoft = Color(hex: 0x55594C)
    static let inkMuted = Color(hex: 0x666A5B)

    // MARK: - Rules

    static let rule = Color(hex: 0xD4D4C7)
    static let ruleStrong = Color(hex: 0xB8B9AB)

    // MARK: - Signal colours

    /// Primary accent: electric cobalt. Used as a fill behind canvas text.
    static let accent = Color(hex: 0x2F4BFF)
    /// Readable cobalt for text on paper.
    static let accentDeep = Color(hex: 0x1B2FA8)
    /// Lifted cobalt for text, dots and strokes on dark media.
    static let accentBright = Color(hex: 0x8FA4FF)
    static let signal = Color(hex: 0xB83E20)
    static let amber = Color(hex: 0x8F5600)
    static let ok = Color(hex: 0x1F6B45)

    /// Status colours lifted for dark media surfaces.
    static let signalBright = Color(hex: 0xFF7A5C)
    static let amberBright = Color(hex: 0xF2B03D)
    static let okBright = Color(hex: 0x4DCFA0)

    // MARK: - Status aliases

    static let success = ok
    static let warning = amber
    static let danger = signal
}

// MARK: - Typography

enum AeroType {
    /// Oversized editorial headline.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy)
    }

    /// Instrument numerals.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Uppercase micro-label.
    static func label(_ size: CGFloat = 9) -> Font {
        .system(size: size, weight: .bold, design: .monospaced)
    }

    /// Reading text.
    static func text(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight)
    }
}

// MARK: - Surfaces

extension View {
    /// Paper panel with a hairline border and a subtle radius.
    func aeroPanel(radius: CGFloat = 10,
                   fill: Color = AeroTheme.surface,
                   stroke: Color = AeroTheme.rule,
                   lineWidth: CGFloat = 1) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(stroke, lineWidth: lineWidth)
            )
    }

    /// Soft lift used sparingly (floating controls only).
    func aeroLift(_ strength: Double = 0.16) -> some View {
        self.shadow(color: AeroTheme.ink.opacity(strength), radius: 18, x: 0, y: 8)
    }
}
