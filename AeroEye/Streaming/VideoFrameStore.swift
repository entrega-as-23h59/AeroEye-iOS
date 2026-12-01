//
//  VideoFrameStore.swift
//  AeroEye
//
//  Receives decoded video frames from WebRTC and keeps the newest one for the
//  Metal renderer. Frames are converted to I420 once so the renderer only has
//  to copy the three planes into textures.
//

import Foundation
import WebRTC

final class VideoFrameStore: NSObject, RTCVideoRenderer {

    struct Snapshot {
        let frame: RTCVideoFrame
        let buffer: RTCI420Buffer
        let generation: UInt64
    }

    /// Called on the main queue the first time a frame arrives (and whenever
    /// the frame size changes).
    var onVideoSizeChange: ((CGSize) -> Void)?

    private let lock = NSLock()
    private var latestFrame: RTCVideoFrame?
    private var latestBuffer: RTCI420Buffer?
    private var generation: UInt64 = 0
    private var reportedSize: CGSize = .zero
    private var hasReported = false

    // MARK: - RTCVideoRenderer

    func setSize(_ size: CGSize) {
        // The real size is taken from each decoded frame.
    }

    func renderFrame(_ frame: RTCVideoFrame?) {
        guard let frame = frame else { return }

        let i420Frame: RTCVideoFrame
        if frame.buffer is RTCI420Buffer {
            i420Frame = frame
        } else {
            i420Frame = frame.newI420()
        }

        guard let buffer = i420Frame.buffer as? RTCI420Buffer else { return }

        lock.lock()
        latestFrame = i420Frame
        latestBuffer = buffer
        generation &+= 1
        lock.unlock()

        let size = CGSize(width: CGFloat(buffer.width), height: CGFloat(buffer.height))
        if !hasReported || size != reportedSize {
            hasReported = true
            reportedSize = size
            DispatchQueue.main.async { [weak self] in
                self?.onVideoSizeChange?(size)
            }
        }
    }

    // MARK: - Renderer access

    /// The newest frame, retained for the duration of the returned snapshot.
    func current() -> Snapshot? {
        lock.lock()
        defer { lock.unlock() }

        guard let frame = latestFrame, let buffer = latestBuffer else { return nil }
        return Snapshot(frame: frame, buffer: buffer, generation: generation)
    }

    func clear() {
        lock.lock()
        latestFrame = nil
        latestBuffer = nil
        generation = 0
        reportedSize = .zero
        hasReported = false
        lock.unlock()
    }
}
