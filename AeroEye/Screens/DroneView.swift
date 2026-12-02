//
//  DroneView.swift
//  AeroEye
//
//  Live 360° drone stream over WHEP. The panorama is rendered by Metal so it
//  keeps its natural proportions, and the look joystick lets the viewer turn
//  the camera around the sphere.
//

import SwiftUI

struct DroneView: View {
    var isActive: Bool = true

    @AppStorage("aeroeye.drone.streamURL") private var streamURL = WHEPStreamController.defaultURLString
    @StateObject private var stream = WHEPStreamController()

    @State private var isEditingURL = false
    @State private var lastDragTranslation: CGSize = .zero

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            viewer
            sourceBar
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .frame(maxWidth: 820, maxHeight: .infinity, alignment: .topLeading)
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
        .sheet(isPresented: $isEditingURL) {
            StreamURLEditor(currentURL: streamURL) { newURL in
                streamURL = newURL
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("DRONE 02 · LIVE LINK")
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(1.2)
                .foregroundColor(AeroTheme.navy.opacity(0.55))

            Text("Live Stream")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(AeroTheme.ink)

            Text("360° panoramic view · drag the feed or use the stick to look around")
                .font(.system(size: 12))
                .foregroundColor(AeroTheme.secondary)
                .lineLimit(2)
        }
    }

    // MARK: - Viewer

    private var viewer: some View {
        ZStack {
            PanoramaVideoView(
                frameStore: stream.frameStore,
                camera: stream.camera,
                isActive: isActive && !isEditingURL
            )

            // Soft shading behind the controls so they stay legible.
            LinearGradient(
                colors: [Color.black.opacity(0.38), .clear],
                startPoint: .top,
                endPoint: .center
            )
            .allowsHitTesting(false)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.40)],
                startPoint: .center,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topOverlay
                Spacer(minLength: 0)
                bottomOverlay
            }
            .padding(14)

            loadingOverlay
            failureOverlay
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.06))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: AeroTheme.navy.opacity(0.20), radius: 18, x: 0, y: 10)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .gesture(lookDragGesture)
    }

    private var topOverlay: some View {
        HStack(alignment: .top, spacing: 10) {
            streamStatusPill

            Spacer(minLength: 8)

            overlayButton(systemName: "scope", label: "Reset view") {
                withAnimation(.easeOut(duration: 0.2)) {
                    stream.camera.reset()
                }
            }
        }
    }

    private var bottomOverlay: some View {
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

    // MARK: - Source bar

    private var sourceBar: some View {
        HStack(spacing: 11) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(AeroTheme.navy)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AeroTheme.navyTint)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("STREAM SOURCE")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(0.9)
                    .foregroundColor(AeroTheme.tertiary)

                Text(sourceDescription)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AeroTheme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 6)

            Button {
                isEditingURL = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "link")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Change")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(AeroTheme.navy)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Capsule().fill(AeroTheme.navyTint))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("drone.changeStreamURL")

            Button {
                stream.connect(to: streamURL)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(AeroTheme.navy))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Reconnect stream")
        }
        .padding(10)
        .aeroCard(cornerRadius: 16)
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

    private var sourceDescription: String {
        guard let url = URL(string: streamURL) else { return streamURL }
        let host = url.host ?? url.absoluteString
        let path = url.path
        return path.isEmpty || path == "/" ? host : host + path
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

// MARK: - URL editor

private struct StreamURLEditor: View {
    let currentURL: String
    let onSave: (String) -> Void

    @Environment(\.presentationMode) private var presentationMode
    @State private var draftURL: String
    @FocusState private var isFocused: Bool

    init(currentURL: String, onSave: @escaping (String) -> Void) {
        self.currentURL = currentURL
        self.onSave = onSave
        _draftURL = State(initialValue: currentURL)
    }

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("WHEP ENDPOINT")
                        .font(.system(size: 9.5, weight: .semibold))
                        .tracking(1.1)
                        .foregroundColor(AeroTheme.navy.opacity(0.55))

                    Text("Stream URL")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(AeroTheme.ink)
                }

                VStack(alignment: .leading, spacing: 8) {
                    TextField("http://…/whep", text: $draftURL)
                        .font(.system(size: 14))
                        .foregroundColor(AeroTheme.ink)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)
                        .focused($isFocused)
                        .padding(13)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AeroTheme.canvas)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(AeroTheme.hairline, lineWidth: 1)
                        )

                    Text("The app sends a receive-only WebRTC offer to this WHEP endpoint. Use the default source for Drone 02, or paste another WHEP URL.")
                        .font(.system(size: 11.5))
                        .foregroundColor(AeroTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    draftURL = WHEPStreamController.defaultURLString
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Use Drone 02 default")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(AeroTheme.navy)
                }
                .buttonStyle(PlainButtonStyle())

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .background(AeroTheme.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .disabled(!isValidURL)
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onAppear {
            isFocused = true
        }
    }

    private var isValidURL: Bool {
        let trimmed = draftURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return false
        }
        return url.host?.isEmpty == false
    }

    private func save() {
        guard isValidURL else { return }
        onSave(draftURL.trimmingCharacters(in: .whitespacesAndNewlines))
        presentationMode.wrappedValue.dismiss()
    }
}

struct DroneView_Previews: PreviewProvider {
    static var previews: some View {
        DroneView(isActive: false)
    }
}
