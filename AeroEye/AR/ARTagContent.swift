//
//  ARTagContent.swift
//  AeroEye
//
//  Decodes the annotation JSON and turns it into SceneKit geometry that can be
//  anchored to a detected AprilTag.
//

import Foundation
import SceneKit
import UIKit
import simd

enum ARTagContent {

    // MARK: - JSON model

    struct Point: Decodable {
        let x: Double
        let y: Double
        let z: Double

        var sceneVector: SCNVector3 {
            SCNVector3(Float(x), Float(y), Float(z))
        }
    }

    struct Annotation: Decodable {
        let tagId: Int
        let toolType: String
        let colorHex: String
        let width: Double
        let localPoints: [Point]
    }

    // MARK: - Loading

    /// Loads `example.json` from the app bundle. The root object maps a tag ID
    /// (as a string) to the annotations recorded for that tag.
    static func loadAnnotations(bundle: Bundle = .main) -> [Int: [Annotation]] {
        guard let url = bundle.url(forResource: "example", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return [:]
        }

        let decoder = JSONDecoder()
        guard let raw = try? decoder.decode([String: [Annotation]].self, from: data) else {
            return [:]
        }

        var result: [Int: [Annotation]] = [:]
        for (key, annotations) in raw {
            if let tagId = Int(key) {
                result[tagId] = annotations
            }
        }
        return result
    }

    // MARK: - Scene graph

    /// The JSON points are stored in the capture device's frame, not centred on
    /// the tag (they span several metres). For testing we re-centre the whole
    /// drawing on the detected tag and shrink it to this maximum size (metres)
    /// so every stroke is actually visible in the camera view.
    private static let annotationTargetExtent: Float = 0.6

    /// Builds the complete node for one tag: a small tag outline, the decoded
    /// annotation drawing and a floating label.
    static func makeTagNode(
        id: Int,
        annotations: [Annotation],
        tagSize: Double
    ) -> SCNNode {
        let root = SCNNode()
        root.name = "AprilTag-\(id)"

        root.addChildNode(makeTagOutline(tagSize: tagSize))
        root.addChildNode(makeDrawingNode(annotations: annotations))
        root.addChildNode(makeLabelNode(id: id, tagSize: tagSize))

        return root
    }

    private static func makeDrawingNode(annotations: [Annotation]) -> SCNNode {
        let container = SCNNode()
        container.name = "Annotations"

        var minPoint = simd_float3(repeating: .greatestFiniteMagnitude)
        var maxPoint = simd_float3(repeating: -.greatestFiniteMagnitude)
        var pointCount = 0

        for annotation in annotations {
            let color = UIColor(hexRGBA: annotation.colorHex) ?? .systemRed
            let radius = max(CGFloat(annotation.width) / 2, 0.002)
            let points = annotation.localPoints.map(\.sceneVector)

            guard !points.isEmpty else { continue }

            for point in points {
                let vector = simd_float3(point.x, point.y, point.z)
                minPoint = simd_min(minPoint, vector)
                maxPoint = simd_max(maxPoint, vector)
                pointCount += 1
            }

            if points.count == 1 {
                let sphere = SCNSphere(radius: radius * 1.4)
                sphere.firstMaterial?.diffuse.contents = color
                sphere.firstMaterial?.lightingModel = .constant
                let dot = SCNNode(geometry: sphere)
                dot.position = points[0]
                container.addChildNode(dot)
                continue
            }

            for index in 0..<(points.count - 1) {
                if let segment = makeTube(
                    from: points[index],
                    to: points[index + 1],
                    radius: radius,
                    color: color
                ) {
                    container.addChildNode(segment)
                }
            }
        }

        guard pointCount > 0 else { return container }

        // Move the drawing's bounding-box centre onto the tag and scale the
        // whole thing down so it fits in a compact block around the marker.
        let center = (minPoint + maxPoint) / 2
        let extent = maxPoint - minPoint
        let largestExtent = max(extent.x, max(extent.y, extent.z))
        let scale = largestExtent > 0.0001 ? annotationTargetExtent / largestExtent : 1

        container.scale = SCNVector3(scale, scale, scale)
        container.position = SCNVector3(
            -center.x * scale,
            -center.y * scale,
            -center.z * scale
        )

        return container
    }

    private static func makeTagOutline(tagSize: Double) -> SCNNode {
        let container = SCNNode()
        let half = Float(tagSize / 2)
        let color = UIColor(red: 0.35, green: 0.92, blue: 0.55, alpha: 0.95)
        let radius: CGFloat = 0.0015

        let corners = [
            SCNVector3(-half, half, 0.001),
            SCNVector3(half, half, 0.001),
            SCNVector3(half, -half, 0.001),
            SCNVector3(-half, -half, 0.001)
        ]

        for index in 0..<corners.count {
            let next = (index + 1) % corners.count
            if let edge = makeTube(
                from: corners[index],
                to: corners[next],
                radius: radius,
                color: color
            ) {
                container.addChildNode(edge)
            }
        }

        return container
    }

    private static func makeLabelNode(id: Int, tagSize: Double) -> SCNNode {
        let text = SCNText(string: "APRILTAG \(id)", extrusionDepth: 0.0015)
        text.font = UIFont.systemFont(ofSize: 0.12, weight: .semibold)
        text.flatness = 0.1
        text.firstMaterial?.diffuse.contents = UIColor.white
        text.firstMaterial?.lightingModel = .constant

        let node = SCNNode(geometry: text)
        node.scale = SCNVector3(0.55, 0.55, 0.55)
        node.position = SCNVector3(0, Float(tagSize / 2) + 0.055, 0.01)

        let billboard = SCNBillboardConstraint()
        billboard.freeAxes = .Y
        node.constraints = [billboard]

        return node
    }

    private static func makeTube(
        from start: SCNVector3,
        to end: SCNVector3,
        radius: CGFloat,
        color: UIColor
    ) -> SCNNode? {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let dz = end.z - start.z
        let length = sqrt(dx * dx + dy * dy + dz * dz)
        guard length > 0.0001 else { return nil }

        let cylinder = SCNCylinder(radius: radius, height: CGFloat(length))
        cylinder.radialSegmentCount = 8
        cylinder.firstMaterial?.diffuse.contents = color
        cylinder.firstMaterial?.lightingModel = .constant

        let node = SCNNode(geometry: cylinder)
        node.position = SCNVector3(
            (start.x + end.x) / 2,
            (start.y + end.y) / 2,
            (start.z + end.z) / 2
        )

        let direction = simd_normalize(simd_float3(dx, dy, dz))
        node.simdOrientation = simd_quatf(from: simd_float3(0, 1, 0), to: direction)

        return node
    }
}

// MARK: - Helpers

private extension UIColor {
    /// Parses `#RRGGBBAA` (or `#RRGGBB`) colours used by the annotation JSON.
    convenience init?(hexRGBA: String) {
        var hex = hexRGBA.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") {
            hex.removeFirst()
        }

        guard hex.count == 6 || hex.count == 8,
              let value = UInt64(hex, radix: 16) else {
            return nil
        }

        let red: CGFloat
        let green: CGFloat
        let blue: CGFloat
        let alpha: CGFloat

        if hex.count == 8 {
            red = CGFloat((value >> 24) & 0xFF) / 255
            green = CGFloat((value >> 16) & 0xFF) / 255
            blue = CGFloat((value >> 8) & 0xFF) / 255
            alpha = CGFloat(value & 0xFF) / 255
        } else {
            red = CGFloat((value >> 16) & 0xFF) / 255
            green = CGFloat((value >> 8) & 0xFF) / 255
            blue = CGFloat(value & 0xFF) / 255
            alpha = 1
        }

        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}
