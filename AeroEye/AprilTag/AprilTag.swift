//
//  AprilTag.swift
//  AeroEye
//
//  Swift wrapper around the vendored AprilTag C library.
//  Vendored from https://github.com/keyqcloud/SwiftAprilTag (MIT).
//

//
//  CameraIntrinsics.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

import Foundation

/// Pinhole-camera intrinsic parameters in pixel units.
///
/// Used by `Detection.estimatePose(intrinsics:tagSize:)` to recover the 6-DOF
/// pose of a detected tag in the camera's coordinate frame. The values are in
/// the same pixel coordinate space as the image you passed to the detector.
///
/// If your image was downsampled or cropped from a higher-resolution sensor
/// frame, scale the intrinsics into the image's pixel space before passing
/// them in:
///
/// ```swift
/// // Source intrinsics measured at the sensor's reference resolution
/// let scale = imageWidth / referenceWidth
/// let scaled = CameraIntrinsics(
///     fx: sourceFx * scale, fy: sourceFy * scale,
///     cx: sourceCx * scale, cy: sourceCy * scale
/// )
/// ```
public struct CameraIntrinsics: Sendable, Equatable {
    /// Horizontal focal length, in pixels.
    public var fx: Double
    /// Vertical focal length, in pixels.
    public var fy: Double
    /// Horizontal principal point (optical center), in pixels.
    public var cx: Double
    /// Vertical principal point (optical center), in pixels.
    public var cy: Double

    public init(fx: Double, fy: Double, cx: Double, cy: Double) {
        self.fx = fx
        self.fy = fy
        self.cx = cx
        self.cy = cy
    }
}

//
//  CameraIntrinsics+AVFoundation.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

#if canImport(AVFoundation) && canImport(CoreGraphics)
import AVFoundation
import CoreGraphics

extension CameraIntrinsics {

    /// Construct camera intrinsics from AVFoundation's `AVCameraCalibrationData`,
    /// optionally rescaling to a target image size.
    ///
    /// `AVCameraCalibrationData.intrinsicMatrix` is reported in the pixel
    /// coordinate space of `intrinsicMatrixReferenceDimensions`. If you ran
    /// detection on a downsampled or differently-sized buffer (e.g. captured
    /// at the sensor's native resolution but processed at 1280×720), pass
    /// the actual image size you used as `imageSize` and this initializer
    /// rescales `fx`, `fy`, `cx`, `cy` proportionally.
    ///
    /// - Parameters:
    ///   - calibration: An `AVCameraCalibrationData` from
    ///     `AVDepthData.cameraCalibrationData` or
    ///     `AVCapturePhoto.cameraCalibrationData`.
    ///   - imageSize: The size of the image the detector ran on. If `nil`,
    ///     uses the calibration's reference dimensions and applies no scaling.
    public init(avCalibrationData calibration: AVCameraCalibrationData,
                imageSize: CGSize? = nil) {
        let K = calibration.intrinsicMatrix
        let refSize = calibration.intrinsicMatrixReferenceDimensions
        let target = imageSize ?? refSize
        let scaleX = Double(target.width) / Double(refSize.width)
        let scaleY = Double(target.height) / Double(refSize.height)
        self.init(
            fx: Double(K.columns.0.x) * scaleX,
            fy: Double(K.columns.1.y) * scaleY,
            cx: Double(K.columns.2.x) * scaleX,
            cy: Double(K.columns.2.y) * scaleY
        )
    }
}
#endif

//
//  Detection.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

import Foundation

/// A single AprilTag detection in image-pixel coordinates.
///
/// `CGPoint` here is the basic struct from Foundation (a pair of CGFloats),
/// available on every Swift platform including Linux. We do not import
/// CoreGraphics because that module is Apple-only.
public struct Detection: Sendable, Equatable {
    /// The decoded tag ID within its family.
    public let id: Int

    /// How many error bits were corrected during decoding. Higher values mean
    /// the decoder had to work harder; very high values raise false-positive risk.
    public let hamming: Int

    /// Quality of the binary decode — average difference between bit intensity
    /// and the decision threshold. Higher numbers indicate better decodes.
    /// Useful for filtering small or distant tags.
    public let decisionMargin: Float

    /// Tag center in image pixel coordinates (sub-pixel accuracy).
    public let center: CGPoint

    /// Tag corners in image pixel coordinates (sub-pixel accuracy).
    /// Order is counter-clockwise around the tag (matching upstream
    /// AprilTag convention).
    public let corners: [CGPoint]

    /// 3x3 homography matrix mapping ideal tag coordinates [-1, 1] at the
    /// outer black-border corners to image pixel coordinates. Stored row-major
    /// (`homography[row * 3 + col]`). Used by `estimatePose(intrinsics:tagSize:)`
    /// and exposed publicly for users who want to perform their own custom
    /// projection, perspective-warp, or homography decomposition.
    public let homography: [Double]

    public init(
        id: Int,
        hamming: Int,
        decisionMargin: Float,
        center: CGPoint,
        corners: [CGPoint],
        homography: [Double]
    ) {
        self.id = id
        self.hamming = hamming
        self.decisionMargin = decisionMargin
        self.center = center
        self.corners = corners
        self.homography = homography
    }
}

//
//  Detection+CGPath.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

#if canImport(CoreGraphics)
import CoreGraphics

extension Detection {

    /// Closed `CGPath` of the detected tag's outer black-border polygon.
    ///
    /// Useful for drawing detection overlays on a `CALayer` (`CAShapeLayer.path`)
    /// or in SwiftUI (`Path(cgPath)`). Coordinates are in the same image-pixel
    /// space as the input you passed to `Detector.detect(...)`. If you're
    /// drawing on top of an `AVCaptureVideoPreviewLayer`, run the corner
    /// points through `layerPointConverted(fromCaptureDevicePoint:)` first to
    /// account for orientation, mirroring, and aspect-fill cropping.
    public var cgPath: CGPath {
        let path = CGMutablePath()
        path.addLines(between: corners)
        path.closeSubpath()
        return path
    }
}
#endif

//
//  Detection+Pose.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

import Foundation

extension Detection {

    /// Estimate the 6-DOF pose of this tag in the camera's coordinate frame.
    ///
    /// Uses the upstream AprilTag library's homography + orthogonal-iteration
    /// solver. Internally reconstructs an `apriltag_detection_t` from the
    /// corner positions and homography matrix this `Detection` already holds,
    /// so it does not require keeping the original C detection alive after
    /// `Detector.detect(...)` returns.
    ///
    /// - Parameters:
    ///   - intrinsics: Camera intrinsic parameters (focal length, principal
    ///     point) in the same pixel coordinate space as the image you fed
    ///     to the detector.
    ///   - tagSize: Physical edge length of the tag's outer black border, in
    ///     the units you want the resulting translation in (typically meters).
    ///     This is the same dimension AprilTag's library uses for its corner
    ///     positions — NOT the full tag image including any white margin
    ///     around the black square.
    /// - Returns: A `TagPose` with rotation, translation, and reprojection
    ///   error, or `nil` if the upstream solver failed (very rare; usually
    ///   indicates a degenerate input).
    public func estimatePose(intrinsics: CameraIntrinsics, tagSize: Double) -> TagPose? {
        guard homography.count == 9, corners.count == 4 else { return nil }

        // Allocate a matd_t for our homography. The C library owns it; we
        // free it after the pose call.
        guard let H = matd_create(3, 3) else { return nil }
        defer { matd_destroy(H) }
        for r in 0..<3 {
            for c in 0..<3 {
                matd_put(H, UInt32(r), UInt32(c), homography[r * 3 + c])
            }
        }

        // Reconstruct a minimal apriltag_detection_t with the fields the
        // pose solver actually reads (id, corners, homography). family is
        // not dereferenced by the pose code path.
        var det = apriltag_detection_t()
        det.family = nil
        det.id = Int32(id)
        det.hamming = Int32(hamming)
        det.decision_margin = decisionMargin
        det.H = H
        det.c.0 = Double(center.x)
        det.c.1 = Double(center.y)
        det.p.0.0 = Double(corners[0].x); det.p.0.1 = Double(corners[0].y)
        det.p.1.0 = Double(corners[1].x); det.p.1.1 = Double(corners[1].y)
        det.p.2.0 = Double(corners[2].x); det.p.2.1 = Double(corners[2].y)
        det.p.3.0 = Double(corners[3].x); det.p.3.1 = Double(corners[3].y)

        // Run pose estimation inside a withUnsafeMutablePointer so the
        // temporary `det` lives across the C call.
        return withUnsafeMutablePointer(to: &det) { detPtr -> TagPose? in
            var info = apriltag_detection_info_t()
            info.det = detPtr
            info.tagsize = tagSize
            info.fx = intrinsics.fx
            info.fy = intrinsics.fy
            info.cx = intrinsics.cx
            info.cy = intrinsics.cy

            var pose = apriltag_pose_t()
            let err = estimate_tag_pose(&info, &pose)

            defer {
                if let R = pose.R { matd_destroy(R) }
                if let t = pose.t { matd_destroy(t) }
            }

            guard let R = pose.R, let t = pose.t else { return nil }

            var rotation = [Float](repeating: 0, count: 9)
            for r in 0..<3 {
                for c in 0..<3 {
                    rotation[r * 3 + c] = Float(matd_get(R, UInt32(r), UInt32(c)))
                }
            }
            var translation = [Float](repeating: 0, count: 3)
            for r in 0..<3 {
                translation[r] = Float(matd_get(t, UInt32(r), 0))
            }

            return TagPose(
                rotation: rotation,
                translation: translation,
                reprojectionError: Float(err)
            )
        }
    }
}

//
//  Detector.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

import Foundation

/// Errors thrown by `Detector`.
public enum AprilTagError: Error, Sendable {
    /// The underlying C detector or family allocation failed.
    case allocationFailed
    /// The provided image data is shorter than `height * stride` bytes.
    case insufficientImageData
    /// The provided dimensions are non-positive or stride is less than width.
    case invalidImageDimensions
}

/// Detects AprilTag fiducial markers in single-channel 8-bit luminance images.
///
/// `Detector` is **not** thread-safe — create one instance per thread, or use
/// external synchronization. The underlying C detector internally parallelizes
/// work across `threadCount` worker threads.
///
/// The detector retains its tag families until it is deinitialized, so a single
/// `Detector` can be reused across many frames without re-allocating per call.
public final class Detector {

    // MARK: - Configuration

    /// Number of worker threads the detector uses internally. Defaults to 1.
    /// Increase to roughly the number of performance cores for best throughput.
    public var threadCount: Int {
        get { Int(td.pointee.nthreads) }
        set { td.pointee.nthreads = Int32(max(1, newValue)) }
    }

    /// Image decimation applied during quad detection. Values > 1 trade detection
    /// accuracy for speed (e.g. `2.0` halves the image dimensions for the quad
    /// detection pass). Decoding still runs at full resolution.
    public var quadDecimate: Float {
        get { td.pointee.quad_decimate }
        set { td.pointee.quad_decimate = newValue }
    }

    /// Standard deviation (in pixels) of the Gaussian blur applied before quad
    /// detection. Helpful for noisy images. `0` disables blurring.
    public var quadSigma: Float {
        get { td.pointee.quad_sigma }
        set { td.pointee.quad_sigma = newValue }
    }

    /// When true, quad edges are snapped to nearby strong gradients after
    /// detection. Recommended; only meaningful when `quadDecimate > 1`.
    public var refineEdges: Bool {
        get { td.pointee.refine_edges }
        set { td.pointee.refine_edges = newValue }
    }

    /// Sharpening applied to the decoded image. Defaults to `0.25`. Helps decode
    /// small tags but may hurt in unusual lighting.
    public var decodeSharpening: Double {
        get { td.pointee.decode_sharpening }
        set { td.pointee.decode_sharpening = newValue }
    }

    // MARK: - Lifecycle

    private let td: UnsafeMutablePointer<apriltag_detector_t>
    private var registeredFamilies: [(family: TagFamily, pointer: UnsafeMutablePointer<apriltag_family_t>)] = []

    /// Creates a detector configured for the given tag families. AeroEye uses
    /// `[.tagStandard41h12]`.
    ///
    /// - Throws: `AprilTagError.allocationFailed` if the underlying C
    ///   detector or any family fails to allocate.
    public init(families: [TagFamily] = [.tagStandard41h12]) throws {
        guard let detector = apriltag_detector_create() else {
            throw AprilTagError.allocationFailed
        }
        self.td = detector

        for family in families {
            guard let cFamily = family.createCFamily() else {
                cleanup()
                throw AprilTagError.allocationFailed
            }
            apriltag_detector_add_family_bits(td, cFamily, TagFamily.defaultBitsCorrected)
            registeredFamilies.append((family, cFamily))
        }
    }

    deinit {
        cleanup()
    }

    private func cleanup() {
        apriltag_detector_clear_families(td)
        for (family, pointer) in registeredFamilies {
            family.destroyCFamily(pointer)
        }
        registeredFamilies.removeAll()
        apriltag_detector_destroy(td)
    }

    // MARK: - Detection

    /// Runs the detector against an 8-bit grayscale image.
    ///
    /// - Parameters:
    ///   - luminance: Raw 8-bit grayscale pixel data, row-major, `height * stride`
    ///     bytes long. Pass the Y-plane of a `kCVPixelFormatType_420YpCbCr8*`
    ///     CVPixelBuffer for AVFoundation captures.
    ///   - width: Image width in pixels.
    ///   - height: Image height in pixels.
    ///   - stride: Row stride in bytes. For a tightly packed grayscale image,
    ///     this equals `width`. CVPixelBuffer planes often have larger strides.
    /// - Returns: Detections in image pixel coordinates. Empty if no tags found.
    /// - Throws: `AprilTagError.invalidImageDimensions` or
    ///   `AprilTagError.insufficientImageData` for malformed inputs.
    public func detect(
        luminance: Data,
        width: Int,
        height: Int,
        stride: Int? = nil
    ) throws -> [Detection] {
        let actualStride = stride ?? width
        guard width > 0, height > 0, actualStride >= width else {
            throw AprilTagError.invalidImageDimensions
        }
        guard luminance.count >= height * actualStride else {
            throw AprilTagError.insufficientImageData
        }

        return try luminance.withUnsafeBytes { rawBuffer -> [Detection] in
            guard let baseAddress = rawBuffer.baseAddress else {
                throw AprilTagError.insufficientImageData
            }
            return detectFromPointer(
                baseAddress: baseAddress.assumingMemoryBound(to: UInt8.self),
                width: width,
                height: height,
                stride: actualStride
            )
        }
    }

    /// Lower-level detect entry point taking a raw pointer. Useful when you
    /// already have a locked CVPixelBuffer plane and want to avoid copying.
    /// The pointer must remain valid for the duration of this call.
    public func detect(
        luminanceBaseAddress baseAddress: UnsafePointer<UInt8>,
        width: Int,
        height: Int,
        stride: Int
    ) throws -> [Detection] {
        guard width > 0, height > 0, stride >= width else {
            throw AprilTagError.invalidImageDimensions
        }
        return detectFromPointer(
            baseAddress: baseAddress,
            width: width,
            height: height,
            stride: stride
        )
    }

    private func detectFromPointer(
        baseAddress: UnsafePointer<UInt8>,
        width: Int,
        height: Int,
        stride: Int
    ) -> [Detection] {
        // image_u8_t has const fields, so we allocate via the C helper and copy
        // row data in. We use the default 96-byte aligned allocator to keep the
        // detector's internal SIMD paths happy; the destination stride may differ
        // from the source stride and we account for that in the row copy below.
        guard let image = image_u8_create(UInt32(width), UInt32(height)) else {
            return []
        }
        defer { image_u8_destroy(image) }

        // Copy row-by-row to honor the destination's stride.
        let dstStride = Int(image.pointee.stride)
        if let dstBuf = image.pointee.buf {
            for row in 0..<height {
                memcpy(
                    dstBuf.advanced(by: row * dstStride),
                    baseAddress.advanced(by: row * stride),
                    width
                )
            }
        }

        guard let zarray = apriltag_detector_detect(td, image) else {
            return []
        }
        defer { apriltag_detections_destroy(zarray) }

        let count = Int(zarray_size(zarray))
        var results: [Detection] = []
        results.reserveCapacity(count)

        for i in 0..<count {
            var detPtr: UnsafeMutablePointer<apriltag_detection_t>? = nil
            withUnsafeMutablePointer(to: &detPtr) { ptr in
                zarray_get(zarray, Int32(i), UnsafeMutableRawPointer(ptr))
            }
            guard let det = detPtr else { continue }
            let d = det.pointee

            let corners: [CGPoint] = [
                CGPoint(x: d.p.0.0, y: d.p.0.1),
                CGPoint(x: d.p.1.0, y: d.p.1.1),
                CGPoint(x: d.p.2.0, y: d.p.2.1),
                CGPoint(x: d.p.3.0, y: d.p.3.1)
            ]

            // Extract the 3x3 homography matrix from the C-side detection
            // into a row-major [Double]. The C library's matd_t uses a
            // flexible-array-member layout that's awkward to read directly
            // from Swift, so we go through the matd_get accessor.
            var homography = [Double](repeating: 0, count: 9)
            if let H = d.H {
                let rows = Int(H.pointee.nrows)
                let cols = Int(H.pointee.ncols)
                if rows == 3 && cols == 3 {
                    for r in 0..<3 {
                        for c in 0..<3 {
                            homography[r * 3 + c] = matd_get(H, UInt32(r), UInt32(c))
                        }
                    }
                }
            }

            results.append(Detection(
                id: Int(d.id),
                hamming: Int(d.hamming),
                decisionMargin: d.decision_margin,
                center: CGPoint(x: d.c.0, y: d.c.1),
                corners: corners,
                homography: homography
            ))
        }

        return results
    }
}

//
//  Detector+CGImage.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

#if canImport(CoreGraphics)
import CoreGraphics
import Foundation

extension Detector {

    /// Detect AprilTags in a `CGImage`.
    ///
    /// Renders the image into an 8-bit grayscale buffer (any color image is
    /// luminance-converted via the device-gray color space) and runs the
    /// detector on that buffer. Stride matches the image width — no padding.
    ///
    /// For best performance on a streaming source, prefer
    /// `detect(pixelBuffer:plane:)` which avoids the conversion when the
    /// pixel buffer already has a luminance plane.
    ///
    /// - Parameter cgImage: Any `CGImage`. Color space, alpha, and bit depth
    ///   don't matter — they're normalized during the grayscale render.
    /// - Returns: Detections in the image's pixel coordinate space.
    /// - Throws: `AprilTagError.invalidImageDimensions` if the image is empty
    ///   or the grayscale render fails.
    public func detect(cgImage: CGImage) throws -> [Detection] {
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else {
            throw AprilTagError.invalidImageDimensions
        }

        let stride = width
        var pixels = Data(count: height * stride)
        let colorSpace = CGColorSpaceCreateDeviceGray()

        let success: Bool = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                    data: base,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: stride,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard success else {
            throw AprilTagError.invalidImageDimensions
        }

        return try detect(
            luminance: pixels,
            width: width,
            height: height,
            stride: stride
        )
    }
}
#endif

//
//  Detector+CVPixelBuffer.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

#if canImport(CoreVideo)
import CoreVideo
import Foundation

extension Detector {

    /// Detect AprilTags in a `CVPixelBuffer`'s luminance plane.
    ///
    /// For `kCVPixelFormatType_420YpCbCr8BiPlanarFullRange` and friends (the
    /// default format produced by AVFoundation video capture), pass `plane: 0`
    /// to use the Y plane directly — no color-space conversion needed.
    ///
    /// For single-plane grayscale buffers, pass `plane: 0`.
    ///
    /// The pixel buffer is locked for read for the duration of the detection.
    ///
    /// - Parameters:
    ///   - pixelBuffer: A planar or grayscale `CVPixelBuffer`.
    ///   - plane: Plane index to use as luminance source. Defaults to `0`.
    /// - Returns: Detections in the plane's pixel coordinates.
    public func detect(pixelBuffer: CVPixelBuffer, plane: Int = 0) throws -> [Detection] {
        let lockResult = CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        guard lockResult == kCVReturnSuccess else {
            throw AprilTagError.insufficientImageData
        }
        defer {
            CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
        }

        let isPlanar = CVPixelBufferIsPlanar(pixelBuffer)
        let width: Int
        let height: Int
        let stride: Int
        let baseAddress: UnsafeMutableRawPointer?

        if isPlanar {
            guard plane < CVPixelBufferGetPlaneCount(pixelBuffer) else {
                throw AprilTagError.invalidImageDimensions
            }
            width = CVPixelBufferGetWidthOfPlane(pixelBuffer, plane)
            height = CVPixelBufferGetHeightOfPlane(pixelBuffer, plane)
            stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, plane)
            baseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, plane)
        } else {
            width = CVPixelBufferGetWidth(pixelBuffer)
            height = CVPixelBufferGetHeight(pixelBuffer)
            stride = CVPixelBufferGetBytesPerRow(pixelBuffer)
            baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer)
        }

        guard let base = baseAddress else {
            throw AprilTagError.insufficientImageData
        }

        return try detect(
            luminanceBaseAddress: base.assumingMemoryBound(to: UInt8.self),
            width: width,
            height: height,
            stride: stride
        )
    }
}
#endif

//
//  Detector+UIImage.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

#if canImport(UIKit)
import UIKit

extension Detector {

    /// Detect AprilTags in a `UIImage`.
    ///
    /// Convenience wrapper that unwraps the `UIImage`'s underlying `CGImage`
    /// and forwards to `detect(cgImage:)`. If the `UIImage` was created from
    /// a `CIImage` source, you may need to bake it to a `CGImage` first via
    /// `CIContext.createCGImage(_:from:)` before calling this method.
    ///
    /// Available on iOS, tvOS, and Mac Catalyst. macOS callers should use
    /// `detect(cgImage:)` directly with `NSImage.cgImage(forProposedRect:...)`.
    ///
    /// - Parameter uiImage: A `UIImage` backed by a `CGImage`.
    /// - Returns: Detections in the image's pixel coordinate space.
    /// - Throws: `AprilTagError.invalidImageDimensions` if the image has no
    ///   underlying CGImage or rendering fails.
    public func detect(uiImage: UIImage) throws -> [Detection] {
        guard let cgImage = uiImage.cgImage else {
            throw AprilTagError.invalidImageDimensions
        }
        return try detect(cgImage: cgImage)
    }
}
#endif

//
//  TagFamily.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//


/// AprilTag tag family. AeroEye only needs `tagStandard41h12`.
public enum TagFamily: String, Sendable, CaseIterable {
    case tagStandard41h12

    /// Bits-corrected parameter passed to `apriltag_detector_add_family_bits`.
    /// `2` is the upstream-recommended default. Larger values consume
    /// significantly more memory for marginal detection-rate gains.
    static let defaultBitsCorrected: Int32 = 2

    internal func createCFamily() -> UnsafeMutablePointer<apriltag_family_t>? {
        switch self {
        case .tagStandard41h12:   return tagStandard41h12_create()
        }
    }

    internal func destroyCFamily(_ family: UnsafeMutablePointer<apriltag_family_t>) {
        switch self {
        case .tagStandard41h12:   tagStandard41h12_destroy(family)
        }
    }
}

//
//  TagPose.swift
//  SwiftAprilTag
//
//  Copyright (c) KeyQ, Inc. (https://www.keyq.cloud)
//  Licensed under the MIT License. See LICENSE for details.
//

import Foundation

/// 6-DOF pose of a detected tag in the camera's coordinate frame.
///
/// The transformation is: any point `p_tag` in the tag's local coordinate
/// frame (origin at the tag center, +X right, +Y up, +Z out of the tag) maps
/// to a point `p_camera = R * p_tag + t` in the camera's coordinate frame.
///
/// Distances are in the same units as the `tagSize` you passed to
/// `Detection.estimatePose` — typically meters.
///
/// Stored as plain `[Float]` for cross-platform portability (Linux Swift has
/// no `simd` module). On Apple platforms, the `simd_float3x3`,
/// `simd_float3`, and `simd_float4x4` accessors below give you the standard
/// math types directly.
public struct TagPose: Sendable, Equatable {
    /// 3x3 rotation matrix, row-major (`rotation[row * 3 + col]`).
    public let rotation: [Float]

    /// 3-element translation vector `(tx, ty, tz)` in the units of `tagSize`.
    public let translation: [Float]

    /// Reprojection error reported by the upstream pose solver. Lower is
    /// better; values much above ~1.0 typically mean the corner detection
    /// was poor or the tag was viewed at an extreme angle. Use this to
    /// filter or weight pose estimates from a stream of detections.
    public let reprojectionError: Float

    public init(rotation: [Float], translation: [Float], reprojectionError: Float) {
        precondition(rotation.count == 9, "rotation must have exactly 9 elements (row-major 3x3)")
        precondition(translation.count == 3, "translation must have exactly 3 elements (x, y, z)")
        self.rotation = rotation
        self.translation = translation
        self.reprojectionError = reprojectionError
    }
}

#if canImport(simd)
import simd

extension TagPose {

    /// Rotation as a `simd_float3x3`. Columns of the simd matrix correspond
    /// to columns of the underlying row-major storage (i.e. simd's
    /// column-major convention is preserved).
    public var rotationMatrix: simd_float3x3 {
        // simd_float3x3 is column-major: each column is a simd_float3.
        // Our rotation is row-major; transpose during conversion.
        let r = rotation
        return simd_float3x3(
            simd_float3(r[0], r[3], r[6]),
            simd_float3(r[1], r[4], r[7]),
            simd_float3(r[2], r[5], r[8])
        )
    }

    /// Translation as a `simd_float3`.
    public var translationVector: simd_float3 {
        simd_float3(translation[0], translation[1], translation[2])
    }

    /// Combined 4x4 homogeneous transform suitable for use with SceneKit,
    /// RealityKit, ARKit, or Metal. Multiplies a `simd_float4` `(x, y, z, 1)`
    /// in the tag's coordinate frame to produce the same point in the
    /// camera's coordinate frame.
    public var transform: simd_float4x4 {
        let r = rotation
        let t = translation
        return simd_float4x4(
            simd_float4(r[0], r[3], r[6], 0),
            simd_float4(r[1], r[4], r[7], 0),
            simd_float4(r[2], r[5], r[8], 0),
            simd_float4(t[0], t[1], t[2], 1)
        )
    }
}
#endif

