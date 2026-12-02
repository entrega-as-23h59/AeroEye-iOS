//
//  WHEPStreamController.swift
//  AeroEye
//
//  Minimal WHEP (WebRTC-HTTP Egress Protocol) playout client. It creates a
//  receive-only video offer, posts it to the stream endpoint and applies the
//  SDP answer. The decoded frames are handed to VideoFrameStore and drawn by
//  the 360° Metal renderer.
//

import Foundation
import CoreGraphics
import WebRTC

enum StreamStatus: Equatable {
    case idle
    case connecting
    case waiting
    case live
    case reconnecting
    case failed(String)

    var isFailure: Bool {
        if case .failed = self { return true }
        return false
    }
}

final class WHEPStreamController: NSObject, ObservableObject {

    static let defaultURLString = "http://aeroeye-video.redylab.dpdns.org/test/whep"

    /// Normalizes an SDP body before handing it to WebRTC. RFC 4566 requires
    /// CRLF line endings and iOS WebRTC's parser rejects a description whose
    /// last line is not newline-terminated (it surfaces as
    /// "SessionDescription is NULL"). Proxies/MediaMTX may return LF-only or a
    /// trimmed body, so rebuild the line endings here.
    static func normalizedSDP(_ sdp: String) -> String {
        var text = sdp

        // Strip a UTF-8 BOM if a proxy added one.
        if text.hasPrefix("\u{FEFF}") {
            text.removeFirst()
        }

        // Drop leading blank lines/whitespace.
        while let first = text.first, first == " " || first == "\t" || first == "\r" || first == "\n" {
            text.removeFirst()
        }

        // Normalize CRLF, CR and LF to CRLF.
        text = text.replacingOccurrences(of: "\r\n", with: "\n")
        text = text.replacingOccurrences(of: "\r", with: "\n")
        text = text.replacingOccurrences(of: "\n", with: "\r\n")

        // Collapse trailing blank lines and guarantee a final CRLF.
        while text.hasSuffix("\r\n\r\n") {
            text.removeLast(2)
        }
        if !text.hasSuffix("\r\n") {
            text += "\r\n"
        }

        return text
    }

    /// Normalizes a user-entered relay address into the MediaMTX WHEP endpoint
    /// exposed by `testing/video_server.ts` (path `/test/whep`). Accepts the
    /// bare host, the `/test` stream URL or the full endpoint.
    static func endpointURL(from url: URL) -> URL? {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host, !host.isEmpty else {
            return nil
        }

        // Old builds pointed at the socket relay; the video relay is separate.
        if host.caseInsensitiveCompare("aeroeye-socket.redylab.dpdns.org") == .orderedSame {
            components.host = "aeroeye-video.redylab.dpdns.org"
        }

        let relayHosts = [
            "aeroeye-video.redylab.dpdns.org",
            "127.0.0.1",
            "localhost"
        ]
        let isRelay = relayHosts.contains {
            components.host?.caseInsensitiveCompare($0) == .orderedSame
        }

        let path = components.path
        if isRelay && (path.isEmpty || path == "/" || path == "/test" || path == "/test/") {
            components.path = "/test/whep"
        }

        return components.url
    }

    @Published private(set) var status: StreamStatus = .idle
    @Published private(set) var hasVideo = false
    @Published private(set) var videoSize: CGSize = .zero

    let camera = PanoramaCamera()
    let frameStore = VideoFrameStore()

    private var factory: RTCPeerConnectionFactory?
    private var peerConnection: RTCPeerConnection?
    private var remoteVideoTrack: RTCVideoTrack?
    private var remoteURL: URL?
    private var sessionURL: URL?

    private var attempt = 0
    private var didPostOffer = false
    private var didApplyAnswer = false
    private var gatheringFallback: DispatchWorkItem?
    private var answerTimeout: DispatchWorkItem?
    private var videoTimeout: DispatchWorkItem?
    private var postTask: URLSessionDataTask?

    override init() {
        super.init()
        frameStore.onVideoSizeChange = { [weak self] size in
            guard let self = self else { return }
            self.cancelVideoTimeout()
            self.videoSize = size
            self.hasVideo = true
            self.status = .live
        }
    }

    deinit {
        postTask?.cancel()
        gatheringFallback?.cancel()
        answerTimeout?.cancel()
        videoTimeout?.cancel()
        peerConnection?.close()
    }

    // MARK: - Public API

    func connect(to urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = URL(string: trimmed),
              let scheme = parsed.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              parsed.host?.isEmpty == false,
              let url = Self.endpointURL(from: parsed) else {
            status = .failed("Enter a valid http or https WHEP stream URL.")
            return
        }

        stop(sendDelete: true)

        attempt += 1
        let currentAttempt = attempt
        remoteURL = url
        status = .connecting
        hasVideo = false
        videoSize = .zero
        didPostOffer = false
        didApplyAnswer = false
        frameStore.clear()

        let configuration = RTCConfiguration()
        configuration.iceServers = [
            RTCIceServer(urlStrings: ["stun:stun.l.google.com:19302",
                                      "stun:stun.cloudflare.com:3478"])
        ]
        configuration.sdpSemantics = .unifiedPlan
        configuration.bundlePolicy = .maxBundle
        configuration.rtcpMuxPolicy = .require
        configuration.continualGatheringPolicy = .gatherOnce

        let constraints = RTCMediaConstraints(mandatoryConstraints: nil,
                                               optionalConstraints: nil)

        let factory = mediaFactory()
        guard let peerConnection = factory.peerConnection(with: configuration,
                                                          constraints: constraints,
                                                          delegate: self) else {
            fail("Unable to create the WebRTC connection.", attempt: currentAttempt)
            return
        }
        self.peerConnection = peerConnection

        let transceiverOptions = RTCRtpTransceiverInit()
        transceiverOptions.direction = .recvOnly
        _ = peerConnection.addTransceiver(of: .video, init: transceiverOptions)

        peerConnection.offer(for: constraints) { [weak self] sdp, error in
            DispatchQueue.main.async {
                guard let self = self, self.attempt == currentAttempt else { return }

                guard let sdp = sdp else {
                    self.fail(error?.localizedDescription ?? "The stream did not accept the offer.",
                              attempt: currentAttempt)
                    return
                }

                peerConnection.setLocalDescription(sdp) { [weak self] error in
                    DispatchQueue.main.async {
                        guard let self = self, self.attempt == currentAttempt else { return }

                        if let error = error {
                            self.fail(error.localizedDescription, attempt: currentAttempt)
                            return
                        }

                        // Give ICE a moment to gather, then send whatever we have.
                        let fallback = DispatchWorkItem { [weak self] in
                            self?.postOfferIfReady(attempt: currentAttempt)
                        }
                        self.gatheringFallback = fallback
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: fallback)

                        self.answerTimeout?.cancel()
                        let timeout = DispatchWorkItem { [weak self] in
                            guard let self = self, self.attempt == currentAttempt,
                                  !self.didApplyAnswer else { return }
                            self.fail("The stream server did not answer in time.", attempt: currentAttempt)
                        }
                        self.answerTimeout = timeout
                        DispatchQueue.main.asyncAfter(deadline: .now() + 18, execute: timeout)
                    }
                }
            }
        }
    }

    func reconnect() {
        if let url = remoteURL {
            connect(to: url.absoluteString)
        }
    }

    func disconnect() {
        stop(sendDelete: true)
    }

    // MARK: - Teardown

    func stop(sendDelete: Bool) {
        attempt += 1

        gatheringFallback?.cancel()
        answerTimeout?.cancel()
        videoTimeout?.cancel()
        gatheringFallback = nil
        answerTimeout = nil
        videoTimeout = nil

        postTask?.cancel()
        postTask = nil

        if let track = remoteVideoTrack {
            track.remove(frameStore)
        }
        remoteVideoTrack = nil

        peerConnection?.close()
        peerConnection = nil

        if sendDelete, let sessionURL = sessionURL {
            var request = URLRequest(url: sessionURL)
            request.httpMethod = "DELETE"
            request.timeoutInterval = 6
            URLSession.shared.dataTask(with: request).resume()
        }
        sessionURL = nil

        frameStore.clear()
        hasVideo = false
        videoSize = .zero
        didPostOffer = false
        didApplyAnswer = false
        status = .idle
    }

    // MARK: - WHEP signalling

    private func postOfferIfReady(attempt: Int) {
        guard self.attempt == attempt, !didPostOffer else { return }
        guard let peerConnection = peerConnection,
              let remoteURL = remoteURL,
              let sdp = peerConnection.localDescription?.sdp else { return }

        didPostOffer = true
        gatheringFallback?.cancel()
        gatheringFallback = nil

        var request = URLRequest(url: remoteURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/sdp", forHTTPHeaderField: "Content-Type")
        request.setValue("application/sdp", forHTTPHeaderField: "Accept")
        request.httpBody = sdp.data(using: .utf8)

        let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self, self.attempt == attempt else { return }
                self.handleOfferResponse(data: data, response: response, error: error, attempt: attempt)
            }
        }
        postTask = task
        task.resume()
    }

    private func handleOfferResponse(data: Data?,
                                     response: URLResponse?,
                                     error: Error?,
                                     attempt: Int) {
        guard self.attempt == attempt else { return }
        postTask = nil

        if let error = error {
            fail("Could not reach the stream: \(error.localizedDescription)", attempt: attempt)
            return
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            fail("The stream server returned an unreadable response.", attempt: attempt)
            return
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let body = data.flatMap { String(data: $0, encoding: .utf8) }?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let detail = body.isEmpty ? "" : " \(String(body.prefix(120)))"
            fail("Stream server error \(httpResponse.statusCode).\(detail)", attempt: attempt)
            return
        }

        if let location = httpResponse.value(forHTTPHeaderField: "Location"),
           let locationURL = URL(string: location, relativeTo: remoteURL)?.absoluteURL {
            sessionURL = locationURL
        }

        guard let data = data,
              let rawAnswer = String(data: data, encoding: .utf8) else {
            fail("The stream server sent an unreadable SDP answer.", attempt: attempt)
            return
        }

        let preview = rawAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !preview.isEmpty, !preview.hasPrefix("<") else {
            fail("The stream server sent an invalid SDP answer.", attempt: attempt)
            return
        }
        guard preview.hasPrefix("v=0") else {
            fail("The stream server did not return SDP: \(String(preview.prefix(120)))",
                 attempt: attempt)
            return
        }

        guard let peerConnection = peerConnection else { return }

        let answer = Self.normalizedSDP(rawAnswer)
        let description = RTCSessionDescription(type: .answer, sdp: answer)
        peerConnection.setRemoteDescription(description) { [weak self] error in
            DispatchQueue.main.async {
                guard let self = self, self.attempt == attempt else { return }

                if let error = error {
                    self.fail("Could not apply the stream answer: \(error.localizedDescription)",
                              attempt: attempt)
                    return
                }

                self.didApplyAnswer = true
                self.answerTimeout?.cancel()
                self.answerTimeout = nil
                self.attachVideoTrackIfAvailable()

                if !self.hasVideo {
                    self.status = .waiting

                    self.videoTimeout?.cancel()
                    let timeout = DispatchWorkItem { [weak self] in
                        guard let self = self, self.attempt == attempt, !self.hasVideo else { return }
                        self.fail("Connected to the stream, but no 360° video arrived.",
                                  attempt: attempt)
                    }
                    self.videoTimeout = timeout
                    DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: timeout)
                }
            }
        }
    }

    // MARK: - Tracks

    private func attachVideoTrackIfAvailable() {
        guard peerConnection != nil else { return }
        for receiver in peerConnection?.receivers ?? [] {
            if let track = receiver.track as? RTCVideoTrack {
                attach(track)
                return
            }
        }
    }

    private func attach(_ track: RTCVideoTrack) {
        if remoteVideoTrack === track {
            return
        }

        remoteVideoTrack?.remove(frameStore)
        remoteVideoTrack = track
        track.add(frameStore)
    }

    // MARK: - Errors

    private func fail(_ message: String, attempt: Int) {
        guard self.attempt == attempt else { return }

        gatheringFallback?.cancel()
        answerTimeout?.cancel()
        videoTimeout?.cancel()
        postTask?.cancel()
        gatheringFallback = nil
        answerTimeout = nil
        videoTimeout = nil
        postTask = nil

        if let track = remoteVideoTrack {
            track.remove(frameStore)
        }
        remoteVideoTrack = nil
        peerConnection?.close()
        peerConnection = nil

        frameStore.clear()
        hasVideo = false
        videoSize = .zero
        status = .failed(message)
    }

    private func cancelVideoTimeout() {
        videoTimeout?.cancel()
        videoTimeout = nil
    }

    private func mediaFactory() -> RTCPeerConnectionFactory {
        if let factory = factory {
            return factory
        }
        let created = RTCPeerConnectionFactory(
            encoderFactory: RTCDefaultVideoEncoderFactory(),
            decoderFactory: RTCDefaultVideoDecoderFactory()
        )
        factory = created
        return created
    }
}

// MARK: - RTCPeerConnectionDelegate

extension WHEPStreamController: RTCPeerConnectionDelegate {

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didChange stateChanged: RTCSignalingState) {
        // Signalling state changes are driven by our offer/answer flow.
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didAdd stream: RTCMediaStream) {
        let videoTrack = stream.videoTracks.first
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.peerConnection === peerConnection,
                  let videoTrack = videoTrack else { return }
            self.attach(videoTrack)
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didRemove stream: RTCMediaStream) {}

    func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didChange newState: RTCIceConnectionState) {
        guard newState == .failed else { return }
        let currentAttempt = attempt
        DispatchQueue.main.async { [weak self] in
            self?.fail("The live link failed. Check the drone and try again.",
                       attempt: currentAttempt)
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didChange newState: RTCIceGatheringState) {
        guard newState == .complete else { return }
        let currentAttempt = attempt
        DispatchQueue.main.async { [weak self] in
            self?.postOfferIfReady(attempt: currentAttempt)
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didGenerate candidate: RTCIceCandidate) {}

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didRemove candidates: [RTCIceCandidate]) {}

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didOpen dataChannel: RTCDataChannel) {}

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didChange newState: RTCPeerConnectionState) {
        let currentAttempt = attempt

        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.attempt == currentAttempt,
                  self.peerConnection === peerConnection else { return }

            switch newState {
            case .connected:
                if self.hasVideo {
                    self.status = .live
                } else if self.status != .live {
                    self.status = .waiting
                }
            case .disconnected:
                if self.status == .live || self.status == .waiting {
                    self.status = .reconnecting
                }
            case .failed:
                self.fail("The live link dropped. Check the drone and try again.",
                          attempt: currentAttempt)
            default:
                break
            }
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didStartReceivingOn transceiver: RTCRtpTransceiver) {
        guard let track = transceiver.receiver.track as? RTCVideoTrack else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.peerConnection === peerConnection else { return }
            self.attach(track)
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didAdd rtpReceiver: RTCRtpReceiver,
                        streams mediaStreams: [RTCMediaStream]) {
        guard let track = rtpReceiver.track as? RTCVideoTrack else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.peerConnection === peerConnection else { return }
            self.attach(track)
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection,
                        didRemove rtpReceiver: RTCRtpReceiver) {}
}
