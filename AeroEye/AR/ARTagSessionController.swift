//
//  ARTagSessionController.swift
//  AeroEye
//
//  Owns the ARKit session, runs tagStandard41h12 AprilTag detection against the
//  camera feed and keeps the decoded annotation content anchored to the tag.
//

import ARKit
import AVFoundation
import Combine
import QuartzCore
import SceneKit
import simd

final class ARTagSessionController: NSObject, ObservableObject, ARSessionDelegate {

    // MARK: - Published state

    @Published private(set) var detectedTagId: Int?
    @Published private(set) var isTagVisible = false
    @Published private(set) var statusText = "Point the camera at a tagStandard41h12 AprilTag"
    @Published private(set) var permissionDenied = false
    @Published private(set) var isSupported = ARWorldTrackingConfiguration.isSupported

    /// Physical edge length of the printed tag, in metres. Pose estimation uses
    /// this to turn the tag's apparent size into a distance.
    private let tagSizeMeters: Double = 0.10

    // MARK: - AR / detection

    let sceneView = ARSCNView(frame: .zero)

    private let detectionQueue = DispatchQueue(
        label: "com.aeroeye.artag.detection",
        qos: .userInitiated
    )

    private var detector: Detector?
    private var detectorFailed = false
    private var hasStarted = false

    /// Guards the detection throttle. ARKit hands us a pixel buffer that it owns,
    /// so we must never queue more than one detection at a time: if a detection
    /// is still running we drop the new frame instead of piling up work (and
    /// holding every buffer in ARKit's pool, which stalls the camera feed).
    private let detectionLock = NSLock()
    private var isDetectionInFlight = false
    private var lastDetectionTime: CFTimeInterval = 0

    /// Minimum time between detection attempts. Detection runs off the main
    /// thread, so a lower rate keeps the camera smooth while still feeling live.
    private let detectionInterval: CFTimeInterval = 0.2

    private var annotationsByTag: [Int: [ARTagContent.Annotation]] = [:]
    private var tagNodes: [Int: SCNNode] = [:]
    private var hideWorkItem: DispatchWorkItem?

    // MARK: - Lifecycle

    override init() {
        super.init()

        annotationsByTag = ARTagContent.loadAnnotations()
        configureScene()
    }

    func start() {
        guard !hasStarted else { return }

        guard isSupported else {
            statusText = "AR world tracking is not supported on this device."
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            runSession()

        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted {
                        self.runSession()
                    } else {
                        self.permissionDenied = true
                        self.statusText = "Camera access is required to detect AprilTags."
                    }
                }
            }

        case .denied, .restricted:
            permissionDenied = true
            statusText = "Camera access is required to detect AprilTags."

        @unknown default:
            permissionDenied = true
            statusText = "Camera access is unavailable."
        }
    }

    func pause() {
        hideWorkItem?.cancel()
        hideWorkItem = nil

        sceneView.session.pause()
        hasStarted = false

        tagNodes.values.forEach { $0.isHidden = true }
        isTagVisible = false
        detectedTagId = nil
        statusText = "Point the camera at a tagStandard41h12 AprilTag"
    }

    // MARK: - Scene setup

    private func configureScene() {
        sceneView.scene = SCNScene()
        // Keep the backdrop dark when the camera feed is unavailable (no
        // permission, unsupported device) so the HUD stays readable.
        sceneView.backgroundColor = .black
        // The annotation geometry uses constant lighting, so ARKit's lighting
        // estimation and a default light are pure overhead here.
        sceneView.automaticallyUpdatesLighting = false
        sceneView.autoenablesDefaultLighting = false
        sceneView.antialiasingMode = .none
        sceneView.preferredFramesPerSecond = 30
        sceneView.session.delegate = self
    }

    private func runSession() {
        guard !hasStarted else { return }
        hasStarted = true
        permissionDenied = false

        let configuration = ARWorldTrackingConfiguration()
        // Tag detection does not need plane detection or environment texturing;
        // both add significant per-frame work and were contributing to the lag.
        configuration.planeDetection = []
        configuration.environmentTexturing = .none
        configuration.frameSemantics = []

        sceneView.session.run(
            configuration,
            options: [.resetTracking, .removeExistingAnchors]
        )
    }

    // MARK: - ARSessionDelegate

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let now = CACurrentMediaTime()

        detectionLock.lock()
        let canStart = !isDetectionInFlight && (now - lastDetectionTime >= detectionInterval)
        if canStart {
            isDetectionInFlight = true
            lastDetectionTime = now
        }
        detectionLock.unlock()

        // A detection is still running (or the throttle window has not elapsed).
        // Dropping this frame is far cheaper than queueing it behind the current
        // detection and risking a backlog of locked camera buffers.
        guard canStart else { return }

        let pixelBuffer = frame.capturedImage
        let intrinsics = frame.camera.intrinsics
        let cameraTransform = frame.camera.transform

        detectionQueue.async { [weak self] in
            guard let self else { return }
            defer { self.clearDetectionInFlight() }
            self.detect(
                pixelBuffer: pixelBuffer,
                intrinsics: intrinsics,
                cameraTransform: cameraTransform
            )
        }
    }

    private func clearDetectionInFlight() {
        detectionLock.lock()
        isDetectionInFlight = false
        detectionLock.unlock()
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.statusText = "AR session error: \(error.localizedDescription)"
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        DispatchQueue.main.async { [weak self] in
            self?.statusText = "AR session interrupted"
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        DispatchQueue.main.async { [weak self] in
            self?.statusText = "Point the camera at a tagStandard41h12 AprilTag"
        }
    }

    // MARK: - Detection (background queue)

    private func detect(
        pixelBuffer: CVPixelBuffer,
        intrinsics: simd_float3x3,
        cameraTransform: simd_float4x4
    ) {
        let detector = makeDetectorIfNeeded()
        guard let detector else {
            DispatchQueue.main.async { [weak self] in
                self?.statusText = "AprilTag detector could not be initialised."
            }
            return
        }

        let detections: [Detection]
        do {
            detections = try detector.detect(pixelBuffer: pixelBuffer)
        } catch {
            return
        }

        guard let best = detections.max(by: { $0.decisionMargin < $1.decisionMargin }) else {
            DispatchQueue.main.async { [weak self] in
                self?.scheduleHide()
            }
            return
        }

        let cameraIntrinsics = CameraIntrinsics(
            fx: Double(intrinsics.columns.0.x),
            fy: Double(intrinsics.columns.1.y),
            cx: Double(intrinsics.columns.2.x),
            cy: Double(intrinsics.columns.2.y)
        )

        guard let pose = best.estimatePose(
            intrinsics: cameraIntrinsics,
            tagSize: tagSizeMeters
        ) else {
            return
        }

        // AprilTag reports the pose in an OpenCV-style camera frame
        // (X right, Y down, Z forward). ARKit's camera frame is X right,
        // Y up, Z backwards, so flip Y and Z before moving to world space.
        var flip = matrix_identity_float4x4
        flip.columns.1.y = -1
        flip.columns.2.z = -1

        let worldFromTag = cameraTransform * flip * pose.transform
        let tagId = best.id

        DispatchQueue.main.async { [weak self] in
            self?.showTag(id: tagId, transform: worldFromTag)
        }
    }

    private func makeDetectorIfNeeded() -> Detector? {
        if let detector {
            return detector
        }
        guard !detectorFailed else { return nil }

        do {
            let created = try Detector(families: [.tagStandard41h12])
            // Leave most of the CPU to ARKit / the camera pipeline. Two worker
            // threads are plenty for a single family and keep the feed smooth.
            created.threadCount = min(2, max(1, ProcessInfo.processInfo.activeProcessorCount - 2))
            created.quadDecimate = 2.0
            created.refineEdges = true
            created.decodeSharpening = 0.25
            detector = created
            return created
        } catch {
            detectorFailed = true
            return nil
        }
    }

    // MARK: - Main-thread scene updates

    private func showTag(id: Int, transform: simd_float4x4) {
        hideWorkItem?.cancel()
        hideWorkItem = nil

        let node = tagNode(for: id)

        if node.parent == nil {
            sceneView.scene.rootNode.addChildNode(node)
        }

        for (otherId, otherNode) in tagNodes where otherId != id {
            otherNode.isHidden = true
        }

        // Update the pose directly. Animating every detection kept the scene
        // continuously redrawing, which competed with the camera for frame time.
        node.simdTransform = transform
        node.isHidden = false

        if detectedTagId != id {
            detectedTagId = id
        }
        if !isTagVisible {
            isTagVisible = true
        }
        statusText = "AprilTag \(id) detected"
    }

    private func scheduleHide() {
        guard isTagVisible else { return }
        hideWorkItem?.cancel()

        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.tagNodes.values.forEach { $0.isHidden = true }
            self.isTagVisible = false
            self.detectedTagId = nil
            self.statusText = "Searching for a tagStandard41h12 AprilTag…"
        }

        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: item)
    }

    private func tagNode(for id: Int) -> SCNNode {
        if let existing = tagNodes[id] {
            return existing
        }

        let node = ARTagContent.makeTagNode(
            id: id,
            annotations: annotationsByTag[id] ?? [],
            tagSize: tagSizeMeters
        )
        tagNodes[id] = node
        return node
    }
}
