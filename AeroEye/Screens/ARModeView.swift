//
//  ARModeView.swift
//  AeroEye
//
//  Full-screen AR experience: detects tagStandard41h12 AprilTags from the live
//  camera feed and anchors the decoded example.json annotations to the tag.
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

            VStack(spacing: 0) {
                topBar

                if controller.isTagVisible, let tagId = controller.detectedTagId {
                    detectionBanner(tagId: tagId)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer(minLength: 0)

                if controller.permissionDenied || !controller.isSupported {
                    unavailablePanel
                } else {
                    statusPill
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 14)
        }
        .background(Color.black)
        .animation(.easeInOut(duration: 0.24), value: controller.isTagVisible)
        .statusBar(hidden: true)
        .onAppear { controller.start() }
        .onDisappear { controller.pause() }
    }

    // MARK: - Chrome

    private var readabilityGradients: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Color.black.opacity(0.45), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 150)

            Spacer(minLength: 0)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 170)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.black.opacity(0.5)))
                    .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 0.5))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Close AR")

            Spacer(minLength: 0)

            VStack(spacing: 2) {
                Text("AR MODE")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.4)

                Text("tagStandard41h12")
                    .font(.system(size: 11, weight: .medium))
                    .opacity(0.75)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(Capsule().fill(Color.black.opacity(0.5)))
            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 0.5))

            Spacer(minLength: 0)

            Color.clear
                .frame(width: 42, height: 42)
        }
    }

    private func detectionBanner(tagId: Int) -> some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(AeroTheme.success.opacity(0.22))
                    .frame(width: 30, height: 30)

                Circle()
                    .fill(AeroTheme.success)
                    .frame(width: 9, height: 9)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("APRILTAG DETECTED")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundColor(AeroTheme.success)

                Text("ID \(tagId) · annotations anchored to the tag")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color.black.opacity(0.62))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(AeroTheme.success.opacity(0.55), lineWidth: 1)
        )
    }

    private var statusPill: some View {
        HStack(spacing: 9) {
            Image(systemName: controller.isTagVisible ? "viewfinder.circle.fill" : "viewfinder")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(controller.isTagVisible ? AeroTheme.success : .white.opacity(0.8))

            Text(controller.statusText)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(Capsule().fill(Color.black.opacity(0.58)))
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))
    }

    private var unavailablePanel: some View {
        VStack(spacing: 12) {
            Image(systemName: controller.permissionDenied ? "camera.fill" : "arkit")
                .font(.system(size: 30, weight: .light))
                .foregroundColor(.white)

            Text(controller.permissionDenied ? "Camera access needed" : "AR unavailable")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white)

            Text(controller.statusText)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.78))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if controller.permissionDenied {
                Button(action: openSettings) {
                    Text("Open Settings")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AeroTheme.navyDeep)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
        .frame(maxWidth: 360)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.black.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
        )
        .padding(.bottom, 6)
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

struct ARModeView_Previews: PreviewProvider {
    static var previews: some View {
        ARModeView()
    }
}
