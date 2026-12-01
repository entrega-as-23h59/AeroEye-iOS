//
//  PanoramaCamera.swift
//  AeroEye
//
//  Holds the viewing direction for the 360° stream.
//
//  The camera is read by the Metal renderer on the render thread and written
//  by the SwiftUI controls on the main thread, so every access is protected by
//  a small lock. Angles are stored in radians; positive pitch looks up and a
//  positive yaw turns to the left.
//

import Foundation
import QuartzCore

final class PanoramaCamera {

    struct Snapshot {
        let yaw: Float
        let pitch: Float
        let verticalFOV: Float
    }

    private let lock = NSLock()

    private var yaw: Float = 0
    private var pitch: Float = 0
    private var verticalFOV: Float = PanoramaCamera.defaultVerticalFOV

    private var lookVelocity = CGSize.zero
    private var lastUpdate = CACurrentMediaTime()

    static let defaultVerticalFOV: Float = 80 * .pi / 180
    static let minVerticalFOV: Float = 42 * .pi / 180
    static let maxVerticalFOV: Float = 105 * .pi / 180

    private static let maxPitch: Float = 85 * .pi / 180
    private static let maxYawSpeed: Float = 1.55   // radians / second
    private static let maxPitchSpeed: Float = 1.15 // radians / second
    private static let panSensitivity: Float = 0.0032 // radians / point

    // MARK: - Renderer access

    /// Returns the current orientation, advancing any held joystick motion by
    /// the elapsed time since the previous call.
    func snapshot() -> Snapshot {
        lock.lock()
        defer { lock.unlock() }

        let now = CACurrentMediaTime()
        let delta = min(max(Float(now - lastUpdate), 0), 0.1)
        lastUpdate = now

        if lookVelocity != .zero {
            yaw -= Float(lookVelocity.width) * Self.maxYawSpeed * delta
            pitch -= Float(lookVelocity.height) * Self.maxPitchSpeed * delta
            wrapAndClamp()
        }

        return Snapshot(yaw: yaw, pitch: pitch, verticalFOV: verticalFOV)
    }

    // MARK: - Controls

    /// Normalised joystick vector, where x is right and y is down.
    func setLookVelocity(_ vector: CGSize) {
        lock.lock()
        lookVelocity = vector
        lock.unlock()
    }

    /// Direct dragging in UIKit points.
    func pan(pointsX: CGFloat, pointsY: CGFloat) {
        lock.lock()
        yaw -= Float(pointsX) * Self.panSensitivity
        pitch -= Float(pointsY) * Self.panSensitivity
        wrapAndClamp()
        lock.unlock()
    }

    /// Multiplicative zoom, e.g. 0.9 zooms in and 1.1 zooms out.
    func zoom(by factor: CGFloat) {
        lock.lock()
        verticalFOV = min(max(verticalFOV * Float(factor), Self.minVerticalFOV), Self.maxVerticalFOV)
        lock.unlock()
    }

    func reset() {
        lock.lock()
        yaw = 0
        pitch = 0
        verticalFOV = Self.defaultVerticalFOV
        lookVelocity = .zero
        lastUpdate = CACurrentMediaTime()
        lock.unlock()
    }

    // MARK: - Helpers

    private func wrapAndClamp() {
        pitch = min(max(pitch, -Self.maxPitch), Self.maxPitch)

        let fullTurn = Float.pi * 2
        if yaw > .pi {
            yaw -= fullTurn
        } else if yaw < -.pi {
            yaw += fullTurn
        }
    }
}
