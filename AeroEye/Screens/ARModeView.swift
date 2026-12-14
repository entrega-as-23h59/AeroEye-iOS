//
//  ARModeView.swift
//  AeroEye
//
//  AR scan HUD: dark instrument plates, cobalt detection signal and
//  hairline framing over the camera feed.
//

import SwiftUI
import UIKit

struct ARModeView: View {
    var onClose: () -> Void = {}

    @StateObject private var controller = ARTagSessionController()

    var body: some View {
        ZStack {
            ARTagSceneView(controller: controller)
                .ignoresSafeArea()

            readabilityGradients

            BracketFrame(inset: 14, length: 20)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                if !controller.permissionDenied && controller.isSupported {
                    statusAndControls
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)

            if controller.isTagVisible, let tagId = controller.detectedTagId {
                detectionBanner(tagId: tagId)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if controller.permissionDenied || !controller.isSupported {
                unavailableOverlay
            }
        }
        .background(AeroTheme.media)
        .statusBar(hidden: true)
        .onAppear { controller.start() }
        .onDisappear { controller.pause() }
    }

    private var readabilityGradients: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.black.opacity(0.55), Color.clear],
                           startPoint: .top, endPoint: .center)
                .frame(height: 150)
            Spacer(minLength: 0)
            LinearGradient(colors: [Color.clear, Color.black.opacity(0.55)],
                           startPoint: .center, endPoint: .bottom)
                .frame(height: 170)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.black.opacity(0.45))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.16), lineWidth: 1)
                    )
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Close AR scan")

            Spacer()

            VStack(spacing: 2) {
                AeroLabel("AR mode", size: 8.5, color: .white)
                Text("tagStandard41h12")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.black.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )

            Spacer()

            Color.clear.frame(width: 38, height: 38)
        }
    }

    private var statusAndControls: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: controller.isTagVisible ? "viewfinder.circle.fill" : "viewfinder")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(controller.isTagVisible ? AeroTheme.accentBright : .white.opacity(0.7))
                Text(controller.statusText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(2)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.black.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )

            Spacer(minLength: 0)

            MonoTag("Vision", tint: .white.opacity(0.5), size: 8)
        }
    }

    private func detectionBanner(tagId: Int) -> some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .stroke(AeroTheme.accentBright, lineWidth: 1)
                    .frame(width: 28, height: 28)
                SignalDot(color: AeroTheme.accentBright, size: 4)
            }

            VStack(alignment: .leading, spacing: 2) {
                AeroLabel("AprilTag detected", size: 8.5, color: AeroTheme.accentBright)
                Text("ID \(tagId) · annotations anchored")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(0.68))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(AeroTheme.accentBright.opacity(0.5), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 60)
    }

    private var unavailableOverlay: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Rectangle()
                        .fill(AeroTheme.amberBright)
                        .frame(width: 8, height: 8)
                        .rotationEffect(.degrees(45))
                    AeroLabel(controller.permissionDenied ? "Camera access needed" : "AR unavailable",
                              size: 9, color: AeroTheme.amberBright)
                }

                Text(controller.statusText)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)

                if controller.permissionDenied {
                    Button(action: openSettings) {
                        Text("Open settings")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.4)
                            .foregroundColor(AeroTheme.canvas)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(AeroTheme.accent)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.top, 2)
                }
            }
            .padding(16)
            .frame(maxWidth: 320, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.black.opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

struct ARModeView_Previews: PreviewProvider {
    static var previews: some View { ARModeView() }
}
