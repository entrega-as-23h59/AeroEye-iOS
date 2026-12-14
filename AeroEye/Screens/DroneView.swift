//
//  DroneView.swift
//  AeroEye
//
//  Live 360° feed with an instrument HUD: dark plates, hairline borders,
//  cobalt signal accents and a restyled look joystick.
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

            BracketFrame(inset: 14, length: 20)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomControls
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)

            loadingOverlay
            failureOverlay
        }
        .background(AeroTheme.media)
        .statusBar(hidden: isActive)
        .contentShape(Rectangle())
        .gesture(lookDragGesture)
        .onAppear {
            migrateLegacyStreamURL()
            if isActive { stream.connect(to: streamURL) }
        }
        .onChange(of: isActive) { active in
            if active { stream.connect(to: streamURL) } else { stream.disconnect() }
        }
        .onChange(of: streamURL) { _ in
            if isActive { stream.connect(to: streamURL) }
        }
    }

    // MARK: - Scrims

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

    // MARK: - Top bar

    private var topBar: some View {
        HStack(alignment: .top, spacing: 10) {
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
            .accessibilityLabel("Close live stream")

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    SignalDot(color: AeroTheme.accentBright, size: 5)
                    AeroLabel("Live stream", size: 8.5, color: .white)
                    AeroLabel("360°", size: 8.5, color: .white.opacity(0.5))
                }
                droneMenu
            }

            Spacer(minLength: 0)

            streamStatusPill
        }
    }

    private var droneMenu: some View {
        Menu {
            ForEach(DroneOption.allCases) { drone in
                Button { selectedDrone = drone } label: {
                    if drone == selectedDrone {
                        Label(drone.rawValue, systemImage: "checkmark")
                    } else {
                        Text(drone.rawValue)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                DroneGlyph(color: .white.opacity(0.85), lineWidth: 1, size: 13)
                Text(selectedDrone.rawValue.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .opacity(0.65)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.black.opacity(0.45))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
        }
        .accessibilityLabel("Select drone")
    }

    private var streamStatusPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusTint)
                .frame(width: 5, height: 5)
            Text(statusText)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(1)
                .foregroundColor(.white)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color.black.opacity(0.45))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(statusTint.opacity(0.55), lineWidth: 1)
        )
    }

    // MARK: - Bottom controls

    private var bottomControls: some View {
        HStack(alignment: .bottom, spacing: 12) {
            LookJoystick { vector in
                stream.camera.setLookVelocity(vector)
            }

            Spacer(minLength: 0)

            VStack(spacing: 6) {
                zoomButton(systemName: "plus", label: "Zoom in") {
                    stream.camera.zoom(by: 0.9)
                }
                zoomButton(systemName: "minus", label: "Zoom out") {
                    stream.camera.zoom(by: 1.1)
                }
            }

            Spacer(minLength: 0)

            MonoTag("360°", tint: .white.opacity(0.75), size: 8)
        }
    }

    private func zoomButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 36, height: 36)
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
        .accessibilityLabel(label)
    }

    // MARK: - Overlays

    @ViewBuilder
    private var loadingOverlay: some View {
        if stream.status == .connecting || stream.status == .waiting || stream.status == .reconnecting {
            VStack(spacing: 10) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: AeroTheme.accentBright))
                AeroLabel(stream.status == .connecting ? "Connecting stream" : "Waiting for video",
                          size: 8.5, color: .white.opacity(0.75))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.black.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var failureOverlay: some View {
        if case .failed(let message) = stream.status {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Rectangle()
                        .fill(AeroTheme.signalBright)
                        .frame(width: 8, height: 8)
                        .rotationEffect(.degrees(45))
                    AeroLabel("Stream offline", size: 9, color: AeroTheme.signalBright)
                }

                Text(summary(for: message))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.72))
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                Button { stream.connect(to: streamURL) } label: {
                    Text("Reconnect")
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
            }
            .padding(16)
            .frame(maxWidth: 280, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.black.opacity(0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
        }
    }

    /// Server errors can include an HTML body; present only the readable part.
    private func summary(for message: String) -> String {
        let head = message.split(separator: "<").first.map(String.init) ?? message
        let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "The stream could not be reached." : trimmed
    }

    // MARK: - Gesture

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

    // MARK: - Status

    private var statusText: String {
        switch stream.status {
        case .idle:                     return "STANDBY"
        case .connecting:               return "CONNECTING"
        case .waiting:                  return "AWAITING VIDEO"
        case .live:                     return "LIVE"
        case .reconnecting:             return "RECONNECTING"
        case .failed:                   return "OFFLINE"
        }
    }

    private var statusTint: Color {
        switch stream.status {
        case .live:
            return AeroTheme.okBright
        case .connecting, .waiting, .reconnecting:
            return AeroTheme.amberBright
        case .failed:
            return AeroTheme.signalBright
        case .idle:
            return .white.opacity(0.7)
        }
    }

    // MARK: - Migration

    private func migrateLegacyStreamURL() {
        guard let url = URL(string: streamURL), let host = url.host else {
            if streamURL.isEmpty { streamURL = WHEPStreamController.defaultURLString }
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

private enum DroneOption: String, CaseIterable, Identifiable {
    case drone01 = "Drone 01"
    case drone02 = "Drone 02"
    case drone03 = "Drone 03"

    var id: String { rawValue }
}

struct DroneView_Previews: PreviewProvider {
    static var previews: some View { DroneView(isActive: false) }
}
