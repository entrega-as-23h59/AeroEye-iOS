//
//  Theme.swift
//  AeroEye
//
//  Shared colours and surfaces for the AeroEye interface.
//  Modern dark-first palette with luminous cyan-cobalt accents.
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
    // MARK: - Backgrounds

    static let bgPrimary = Color(hex: 0x080C1A)
    static let bgSecondary = Color(hex: 0x101528)

    // MARK: - Accents

    static let primary = Color(hex: 0x38BDF8)
    static let primaryMid = Color(hex: 0x478BF7)
    static let primaryDim = Color(hex: 0x1C6EA2)
    static let accent = Color(hex: 0x818CF8)
    static let accentMid = Color(hex: 0xA78BFA)
    static let accentWarm = Color(hex: 0xFB923C)

    // MARK: - Text

    static let textPrimary = Color(hex: 0xF1F5F9)
    static let textSecondary = Color(hex: 0x94A3B8)
    static let textMuted = Color(hex: 0x64748B)

    // MARK: - Surfaces (glass layers)

    static let glassLight = Color.white.opacity(0.06)
    static let glassMed = Color.white.opacity(0.10)
    static let glassStrong = Color.white.opacity(0.16)
    static let glassBorder = Color.white.opacity(0.12)
    static let glassBorderStrong = Color.white.opacity(0.20)

    // MARK: - Status

    static let success = Color(hex: 0x34D399)
    static let successDim = Color(hex: 0x065F46)
    static let warning = Color(hex: 0xFBBF24)
    static let warningDim = Color(hex: 0x78350F)
    static let danger = Color(hex: 0xF87171)
    static let dangerDim = Color(hex: 0x7F1D1D)

    // MARK: - Gradients

    static let bgGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(hex: 0x080C1A),
                Color(hex: 0x0F1A2E),
                Color(hex: 0x0A1025)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static let primaryGradient: LinearGradient {
        LinearGradient(
            colors: [primary, accentMid],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static let accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentMid, primary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var ambientTop: LinearGradient {
        LinearGradient(
            colors: [primary.opacity(0.12), primary.opacity(0.0)],
            startPoint: .top,
            endPoint: .center
        )
    }

    static var ambientBottom: LinearGradient {
        LinearGradient(
            colors: [accent.opacity(0.08), accent.opacity(0.0)],
            startPoint: .center,
            endPoint: .bottom
        )
    }

    static var orbGradient: RadialGradient {
        RadialGradient(
            colors: [primary.opacity(0.25), primary.opacity(0.0)],
            center: .center,
            startRadius: 0,
            endRadius: 250
        )
    }
}

// MARK: - View Utilities

extension View {
    /// Frosted-glass surface with subtle border.
    func glassSurface(opacity: Double = 0.10, borderColor: Double = 0.12, cornerRadius: CGFloat = 16) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(opacity))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(borderColor), lineWidth: 0.75)
            )
    }

    /// Ambient glow effect behind a view.
    func ambientGlow(color: Color = AeroTheme.primary, radius: CGFloat = 80) -> some View {
        self
            .overlay(
                Circle()
                    .fill(RadialGradient(stops: [
                        .init(color: color.opacity(0.18), location: 0),
                        .init(color: color.opacity(0.0), location: 1)
                    ], center: .center, startRadius: 0, endRadius: radius))
                    .blur(radius: 30)
                    .offset(y: -20),
                alignment: .top
            )
    }

    /// Mesh-dot texture for decorative surfaces.
    func meshTexture() -> some View {
        self.overlay(
            Image("mesh-dots")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .opacity(0.35)
                .allowsHitTesting(false)
        )
    }
}
