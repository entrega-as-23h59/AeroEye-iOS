//
//  DroneView.swift
//  AeroEye
//
//  Fullscreen live 360° drone stream over WHEP. The panorama is rendered by
//  Metal so it keeps its natural proportions, and the look joystick lets the
//  viewer turn the camera around the sphere.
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
            PanoramaVideoView(
                frameStore: stream.frameStore,
                camera: stream.camera,
                isActive: isActive
            )
            .ignoresSafeArea()

            readabilityGradients

            VStack(spacing: 0) {
                topBar

                Spacer(minLength: 0)

                bottomBar
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 18)

            loadingOverlay
            failureOverlay
        }
        .background(Color.black)
        .statusBar(hidden: isActive)
        .contentShape(Rectangle())
        .gesture(lookDragGesture)
        .onAppear {
            migrateLegacyStreamURL()
            if isActive {
                stream.connect(to: streamURL)
            }
        }
        .onChange(of: isActive) { active in
            if active {
                stream.connect(to: streamURL)
            } else {
                stream.disconnect()
            }
        }
        .onChange(of: streamURL) { _ in
            if isActive {
                stream.connect(to: streamURL)
            }
        }
    }

    // MARK: - Chrome

    private var readabilityGradients: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Color.black.opacity(0.58), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 170)

            Spacer(minLength: 0)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.58)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 190)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.black.opacity(0.48)))
                    .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 0.5))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Close live stream")

            VStack(alignment: .leading, spacing: 7) {
                Text("Live Stream")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)

                droneMenu
            }

            Spacer(minLength: 8)

            streamStatusPill
        }
    }

    private var droneMenu: some View {
        Menu {
            ForEach(DroneOption.allCases) { drone in
                Button {
                    selectedDrone = drone
                } label: {
                    if drone == selectedDrone {
                        Label(drone.rawValue, systemImage: "checkmark")
                    } else {
                        Text(drone.rawValue)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                DroneGlyph(color: .white, lineWidth: 1.4, size: 17)

                Text(selectedDrone.rawValue)
                    .font(.system(size: 12.5, weight: .semibold))

                Image(systemName: "chevron.down")
                    .font(.system(size: 9.5, weight: .bold))
                    .opacity(0.85)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.black.opacity(0.48)))
            .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 0.5))
        }
        .accessibilityLabel("Select drone")
    }

    private var bottomBar: some View {
        HStack(alignment: .bottom, spacing: 12) {
            LookJoystick { vector in
                stream.camera.setLookVelocity(vector)
            }

            Spacer(minLength: 0)

            VStack(spacing: 8) {
                overlayButton(systemName: "plus", label: "Zoom in") {
                    stream.camera.zoom(by: 0.9)
                }

                overlayButton(systemName: "minus", label: "Zoom out") {
                    stream.camera.zoom(by: 1.1)
                }

                Text("360°")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.black.opacity(0.42)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
            }
        }
    }

    private var streamStatusPill: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(statusTint)
                .frame(width: 6, height: 6)

            Text(statusText)
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.8)
                .foregroundColor(.white)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Capsule().fill(Color.black.opacity(0.46)))
        .overlay(Capsule().stroke(statusTint.opacity(0.45), lineWidth: 1))
    }

    private func overlayButton(systemName: String,
                               label: String,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.black.opacity(0.42)))
                .overlay(Circle().stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private var loadingOverlay: some View {
        if stream.status == .connecting || stream.status == .waiting || stream.status == .reconnecting {
            VStack(spacing: 10) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))

                Text(stream.status == .connecting
                     ? "Negotiating 360° stream…"
                     : "Waiting for video…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.82))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black.opacity(0.46))
            )
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var failureOverlay: some View {
        if case .failed(let message) = stream.status {
            VStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundColor(Color(hex: 0xFF9A93))

                Text("Stream unavailable")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text(message)
                    .font(.system(size: 11.5))
                    .foregroundColor(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    stream.connect(to: streamURL)
                } label: {
                    Text("Try again")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(AeroTheme.navyDeep)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.top, 2)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
            .frame(maxWidth: 300)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.black.opacity(0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
    }

    // MARK: - Gestures

    private var lookDragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                let dx = value.translation.width - lastDragTranslation.width
                let dy = value.translation.height - lastDragTranslation.height
                stream.camera.pan(pointsX: dx, pointsY: dy)
                lastDragTranslation = value.translation
            }
            .onEnded { _ in
                lastDragTranslation = .zero
            }
    }

    // MARK: - Presentation helpers

    private var statusText: String {
        switch stream.status {
        case .idle:
            return "STANDBY"
        case .connecting:
            return "CONNECTING"
        case .waiting:
            return "AWAITING VIDEO"
        case .live:
            return "LIVE"
        case .reconnecting:
            return "RECONNECTING"
        case .failed:
            return "OFFLINE"
        }
    }

    private var statusTint: Color {
        switch stream.status {
        case .live:
            return Color(hex: 0x45E0A2)
        case .connecting, .waiting, .reconnecting:
            return AeroTheme.warningBright
        case .failed:
            return Color(hex: 0xFF7269)
        case .idle:
            return Color(hex: 0xB9C0CC)
        }
    }

    /// Replaces stream URLs saved by older builds (socket relay or a bare
    /// video-relay host) with the working WHEP endpoint.
    private func migrateLegacyStreamURL() {
        guard let url = URL(string: streamURL), let host = url.host else {
            if streamURL.isEmpty {
                streamURL = WHEPStreamController.defaultURLString
            }
            return
        }

        let path = url.path
        let needsEndpointPath = path.isEmpty || path == "/" || path == "/test" || path == "/test/"
        let isLegacyHost = host.caseInsensitiveCompare("aeroeye-socket.redylab.dpdns.org") == .orderedSame
        let isVideoHost = host.caseInsensitiveCompare("aeroeye-video.redylab.dpdns.org") == .orderedSame

        if isLegacyHost || (isVideoHost && needsEndpointPath) {
            streamURL = WHEPStreamController.defaultURLString
        }
    }
}

// MARK: - Drone picker

private enum DroneOption: String, CaseIterable, Identifiable {
    case drone01 = "Drone 01"
    case drone02 = "Drone 02"
    case drone03 = "Drone 03"

    var id: String { rawValue }
}

struct DroneView_Previews: PreviewProvider {
    static var previews: some View {
        DroneView(isActive: false)
    }
}
