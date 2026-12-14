//
//  DroneView.swift
//  AeroEye
//

import SwiftUI

struct DroneView: View {
    var isActive: Bool = true
    var onClose: () -> Void = {}

    @AppStorage("aeroeye.drone.streamURL") private var streamURL = WHEPStreamController.defaultURLString
    @StateObject private var stream = WHEPStreamController()

    @State private var selectedDrone: DroneOption = .drone02
    @State private var lastDragTranslation: CGSize = .zero

    var body: some View {
        ZStack {
            PanoramaVideoView(frameStore: stream.frameStore, camera: stream.camera, isActive: isActive)
                .ignoresSafeArea()

            readabilityGradients

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomControls
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)

            loadingOverlay
            failureOverlay
        }
        .background(Color.black)
        .statusBar(hidden: isActive)
        .contentShape(Rectangle())
        .gesture(lookDragGesture)
        .onAppear { migrateLegacyStreamURL(); if isActive { stream.connect(to: streamURL) } }
        .onChange(of: isActive) { active in
            if active { stream.connect(to: streamURL) } else { stream.disconnect() }
        }
        .onChange(of: streamURL) { _ in
            if isActive { stream.connect(to: streamURL) }
        }
    }

    private var readabilityGradients: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.black.opacity(0.5), Color.clear], startPoint: .top, endPoint: .center)
                .frame(height: 140)
            Spacer(minLength: 0)
            LinearGradient(colors: [Color.clear, Color.black.opacity(0.5)], startPoint: .center, endPoint: .bottom)
                .frame(height: 160)
        }.ignoresSafeArea().allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 10) {
            Button(action: onClose) {
                Circle().fill(Color.black.opacity(0.4))
                    .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 0.5))
                    .frame(width: 40, height: 40)
                    .overlay(Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(.white))
            }.buttonStyle(PlainButtonStyle()).accessibilityLabel("Close live stream")

            Spacer()

            VStack(alignment: .leading, spacing: 6) {
                Text("LIVE STREAM").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundColor(.white)
                    .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)
                droneMenu
            }

            Spacer()
            streamStatusPill
        }
    }

    private var droneMenu: some View {
        Menu { ForEach(DroneOption.allCases) { drone in
            Button { selectedDrone = drone } label: {
                if drone == selectedDrone { Label(drone.rawValue, systemImage: "checkmark") }
                else { Text(drone.rawValue) }
            }
        }} label: {
            HStack(spacing: 6) {
                DroneGlyph(color: .white.opacity(0.85), lineWidth: 1.2, size: 15)
                Text(selectedDrone.rawValue).font(.system(size: 12, weight: .semibold))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).opacity(0.7)
            }.foregroundColor(.white).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.4)))
                .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 0.5))
        }.accessibilityLabel("Select drone")
    }

    private var bottomControls: some View {
        HStack(alignment: .center, spacing: 12) {
            LookJoystick { vector in stream.camera.setLookVelocity(vector) }
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                zoomButton(systemName: "plus", label: "Zoom in") { stream.camera.zoom(by: 0.9) }
                zoomButton(systemName: "minus", label: "Zoom out") { stream.camera.zoom(by: 1.1) }
            }
            Spacer(minLength: 0)
            Text("360°").font(.system(size: 9, weight: .bold)).tracking(0.8)
                .foregroundColor(.white.opacity(0.75))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.35)))
                .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 0.5))
        }
    }

    private func zoomButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName).font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.black.opacity(0.35)))
                .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 0.5))
        }.buttonStyle(PlainButtonStyle()).accessibilityLabel(label)
    }

    private var streamStatusPill: some View {
        HStack(spacing: 6) {
            Circle().fill(statusTint).frame(width: 5, height: 5)
            Text(statusText).font(.system(size: 10, weight: .bold)).tracking(0.6).foregroundColor(.white)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.4)))
        .overlay(Capsule().stroke(statusTint.opacity(0.3), lineWidth: 0.5))
    }

    @ViewBuilder
    private var loadingOverlay: some View {
        if stream.status == .connecting || stream.status == .waiting || stream.status == .reconnecting {
            VStack(spacing: 8) {
                ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white))
                Text(stream.status == .connecting ? "Connecting stream…" : "Waiting for video…")
                    .font(.system(size: 11.5, weight: .medium)).foregroundColor(.white.opacity(0.75))
            }.padding(.horizontal, 18).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.4)))
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var failureOverlay: some View {
        if case .failed(let message) = stream.status {
            VStack(spacing: 8) {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 24, weight: .medium))
                    .foregroundColor(Color(hex: 0xFF9A93))
                Text("Stream offline").font(.system(size: 14.5, weight: .semibold)).foregroundColor(.white)
                Text(message).font(.system(size: 11)).foregroundColor(.white.opacity(0.65))
                    .multilineTextAlignment(.center).lineLimit(4).fixedSize(horizontal: false, vertical: true)
                Button { stream.connect(to: streamURL) } label: {
                    Text("Reconnect").font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(hex: 0x0A1633))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Capsule().fill(Color.white))
                }.buttonStyle(PlainButtonStyle()).padding(.top, 2)
            }.padding(.horizontal, 20).padding(.vertical, 16).frame(maxWidth: 260)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.black.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.5))
        }
    }

    private var lookDragGesture: some Gesture {
        DragGesture(minimumDistance: 8).onChanged { value in
            let dx = value.translation.width - lastDragTranslation.width
            let dy = value.translation.height - lastDragTranslation.height
            stream.camera.pan(pointsX: dx, pointsY: dy)
            lastDragTranslation = value.translation
        }.onEnded { _ in lastDragTranslation = .zero }
    }

    private var statusText: String {
        switch stream.status {
        case .idle: return "STANDBY"; case .connecting: return "CONNECTING"
        case .waiting: return "AWAITING VIDEO"; case .live: return "LIVE"
        case .reconnecting: return "RECONNECTING"; case .failed: return "OFFLINE"
        }
    }

    private var statusTint: Color {
        switch stream.status {
        case .live: return Color(hex: 0x45E0A2)
        case .connecting, .waiting, .reconnecting: return Color(hex: 0xFBBF24)
        case .failed: return Color(hex: 0xFF7269)
        case .idle: return Color(hex: 0xB9C0CC)
        }
    }

    private func migrateLegacyStreamURL() {
        guard let url = URL(string: streamURL), let host = url.host else {
            if streamURL.isEmpty { streamURL = WHEPStreamController.defaultURLString }
            return
        }
        let path = url.path
        let needsEndpointPath = path.isEmpty || path == "/" || path == "/test" || path == "/test/"
        let isLegacyHost = host.caseInsensitiveCompare("aeroeye-socket.redylab.dpdns.org") == .orderedSame
        let isVideoHost = host.caseInsensitiveCompare("aeroeye-video.redylab.dpdns.org") == .orderedSame
        if isLegacyHost || (isVideoHost && needsEndpointPath) { streamURL = WHEPStreamController.defaultURLString }
    }
}

private enum DroneOption: String, CaseIterable, Identifiable {
    case drone01 = "Drone 01"; case drone02 = "Drone 02"; case drone03 = "Drone 03"
    var id: String { rawValue }
}

struct DroneView_Previews: PreviewProvider {
    static var previews: some View { DroneView(isActive: false) }
}
