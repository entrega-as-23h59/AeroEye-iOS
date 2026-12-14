//
//  ARModeView.swift
//  AeroEye
//

import SwiftUI
import UIKit

struct ARModeView: View {
    var onClose: () -> Void = {}

    @StateObject private var controller = ARTagSessionController()

    var body: some View {
        ZStack {
            ARTagSceneView(controller: controller).ignoresSafeArea()

            readabilityGradients

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                statusAndControls
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)

            if controller.isTagVisible, let tagId = controller.detectedTagId {
                detectionBanner(tagId: tagId)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if controller.permissionDenied || !controller.isSupported {
                unavailableOverlay
            }
        }
        .background(Color.black)
        .statusBar(hidden: true)
        .onAppear { controller.start() }
        .onDisappear { controller.pause() }
    }

    private var readabilityGradients: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.black.opacity(0.5), Color.clear],
                           startPoint: .top, endPoint: .center).frame(height: 140)
            Spacer(minLength: 0)
            LinearGradient(colors: [Color.clear, Color.black.opacity(0.5)],
                           startPoint: .center, endPoint: .bottom).frame(height: 160)
        }
        .ignoresSafeArea().allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button(action: onClose) {
                Circle().fill(Color.black.opacity(0.45))
                    .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 0.5))
                    .frame(width: 40, height: 40)
                    .overlay(Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(.white))
            }.buttonStyle(PlainButtonStyle()).accessibilityLabel("Close AR scan")

            Spacer()

            VStack(spacing: 2) {
                Text("AR MODE").font(.system(size: 10, weight: .bold)).tracking(1.5).foregroundColor(.white)
                Text("tagStandard41h12").font(.system(size: 10.5, weight: .medium)).foregroundColor(.white.opacity(0.6))
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(Color.black.opacity(0.5)))
            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))

            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
    }

    private var statusAndControls: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: controller.isTagVisible ? "viewfinder.circle.fill" : "viewfinder")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(controller.isTagVisible ? Color(hex: 0x34D399) : Color.white.opacity(0.7))
                Text(controller.statusText).font(.system(size: 12, weight: .medium)).foregroundColor(.white).lineLimit(2)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Capsule().fill(Color.black.opacity(0.5)))
            .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 0.5))

            Spacer()

            Text("VISION").font(.system(size: 9.5, weight: .bold)).tracking(1)
                .foregroundColor(Color.white.opacity(0.45))
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.06)))
        }
    }

    private func detectionBanner(tagId: Int) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Color(hex: 0x34D399).opacity(0.15)).frame(width: 30, height: 30)
                Circle().fill(Color(hex: 0x34D399)).frame(width: 8, height: 8)
                    .overlay(Circle().fill(Color(hex: 0x34D399).opacity(0.3)).frame(width: 30, height: 30)
                        .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: false), value: tagId))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("APRILTAG DETECTED").font(.system(size: 9.5, weight: .bold)).tracking(1).foregroundColor(Color(hex: 0x34D399))
                Text("ID \(tagId) · annotations anchored").font(.system(size: 12.5, weight: .semibold)).foregroundColor(.white)
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.6)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x34D399).opacity(0.35), lineWidth: 0.75))
        .padding(.bottom, 60)
    }

    private var unavailableOverlay: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Image(systemName: controller.permissionDenied ? "camera.fill" : "arkit")
                    .font(.system(size: 36, weight: .light)).foregroundColor(.white)
                Text(controller.permissionDenied ? "Camera access needed" : "AR unavailable")
                    .font(.system(size: 17, weight: .bold)).foregroundColor(.white)
                Text(controller.statusText).font(.system(size: 13)).foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if controller.permissionDenied {
                    Button(action: openSettings) {
                        Text("Open Settings").font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: 0x0A1633))
                            .padding(.horizontal, 18).padding(.vertical, 9)
                            .background(Capsule().fill(Color.white))
                    }.buttonStyle(PlainButtonStyle()).padding(.top, 4)
                }
            }
            .padding(.horizontal, 22).padding(.vertical, 22)
            .frame(maxWidth: 340)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.black.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 0.5))
        }
        .padding(.bottom, 40)
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

struct ARModeView_Previews: PreviewProvider {
    static var previews: some View { ARModeView() }
}
