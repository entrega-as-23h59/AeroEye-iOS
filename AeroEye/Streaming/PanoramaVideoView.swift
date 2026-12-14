//
//  PanoramaVideoView.swift
//  AeroEye
//
//  Metal renderer that projects an equirectangular 360° video onto the screen
//  using a perspective camera. Because the sphere is sampled with the screen's
//  real aspect ratio the picture keeps its natural proportions on any device.
//

import SwiftUI
import MetalKit
import WebRTC
import QuartzCore

struct PanoramaVideoView: UIViewRepresentable {
    let frameStore: VideoFrameStore
    let camera: PanoramaCamera
    var isActive: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(frameStore: frameStore, camera: camera)
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: context.coordinator.device)
        view.delegate = context.coordinator
        view.device = context.coordinator.device
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.clearColor = MTLClearColorMake(0.02, 0.03, 0.06, 1)
        view.isOpaque = true
        view.backgroundColor = UIColor(red: 0.02, green: 0.03, blue: 0.06, alpha: 1)
        view.enableSetNeedsDisplay = false
        view.isPaused = !isActive
        view.preferredFramesPerSecond = 60
        view.autoResizeDrawable = true
        context.coordinator.prepare(for: view)

        if context.coordinator.device == nil {
            let label = UILabel()
            label.text = "360° preview needs Metal.\nStreaming still connects on a device."
            label.numberOfLines = 0
            label.textAlignment = .center
            label.font = .systemFont(ofSize: 10.5, weight: .medium)
            label.textColor = UIColor.white.withAlphaComponent(0.32)
            label.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                label.topAnchor.constraint(equalTo: view.topAnchor, constant: 150),
                label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
                label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
            ])
            view.isPaused = true
        }

        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        uiView.isPaused = !isActive || context.coordinator.device == nil
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, MTKViewDelegate {

        private struct Uniforms {
            var yaw: Float
            var pitch: Float
            var tanHalfFOVY: Float
            var aspect: Float
        }

        private static let shaderSource = """
        #include <metal_stdlib>
        using namespace metal;

        struct Uniforms {
            float yaw;
            float pitch;
            float tanHalfFOVY;
            float aspect;
        };

        struct VertexOut {
            float4 position [[position]];
            float2 ndc;
        };

        vertex VertexOut panorama_vertex(uint vertexID [[vertex_id]]) {
            float2 uv = float2(vertexID == 1 ? 2.0 : 0.0,
                               vertexID == 2 ? 2.0 : 0.0);
            float2 ndc = uv * 2.0 - 1.0;
            VertexOut out;
            out.position = float4(ndc, 0.0, 1.0);
            out.ndc = ndc;
            return out;
        }

        fragment float4 panorama_fragment(VertexOut in [[stage_in]],
                                          constant Uniforms &uniforms [[buffer(0)]],
                                          texture2d<float> yTexture [[texture(0)]],
                                          texture2d<float> uTexture [[texture(1)]],
                                          texture2d<float> vTexture [[texture(2)]],
                                          sampler videoSampler [[sampler(0)]]) {
            // Ray through this pixel in camera space (forward is -Z).
            float3 ray = normalize(float3(in.ndc.x * uniforms.tanHalfFOVY * uniforms.aspect,
                                          in.ndc.y * uniforms.tanHalfFOVY,
                                          -1.0));

            // Rotate by pitch (X) and yaw (Y).
            float cp = cos(uniforms.pitch);
            float sp = sin(uniforms.pitch);
            float3 pitched = float3(ray.x,
                                    ray.y * cp - ray.z * sp,
                                    ray.y * sp + ray.z * cp);

            float cy = cos(uniforms.yaw);
            float sy = sin(uniforms.yaw);
            float3 direction = float3(pitched.x * cy + pitched.z * sy,
                                      pitched.y,
                                      -pitched.x * sy + pitched.z * cy);

            // Equirectangular lookup.
            float longitude = atan2(direction.x, -direction.z);
            float latitude = asin(clamp(direction.y, -1.0, 1.0));
            float2 uv = float2(longitude / 6.28318530718 + 0.5,
                               0.5 - latitude / 3.14159265359);

            float y = yTexture.sample(videoSampler, uv).r;
            float cb = uTexture.sample(videoSampler, uv).r - 0.5;
            float cr = vTexture.sample(videoSampler, uv).r - 0.5;

            // BT.601 limited range I420 to RGB.
            float luminance = 1.164383 * (y - 0.0627451);
            float red = luminance + 1.596027 * cr;
            float green = luminance - 0.391762 * cb - 0.812968 * cr;
            float blue = luminance + 2.017232 * cb;

            return float4(clamp(float3(red, green, blue), 0.0, 1.0), 1.0);
        }
        """

        let frameStore: VideoFrameStore
        let camera: PanoramaCamera

        let device: MTLDevice?
        private let commandQueue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var sampler: MTLSamplerState?
        private var yTexture: MTLTexture?
        private var uTexture: MTLTexture?
        private var vTexture: MTLTexture?
        private var uploadedGeneration: UInt64 = 0

        init(frameStore: VideoFrameStore, camera: PanoramaCamera) {
            self.frameStore = frameStore
            self.camera = camera
            let device = MTLCreateSystemDefaultDevice()
            self.device = device
            self.commandQueue = device?.makeCommandQueue()
            super.init()
            if device != nil {
                buildPipeline()
            }
        }

        func prepare(for view: MTKView) {
            view.device = device
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard view.drawableSize.width > 0, view.drawableSize.height > 0 else { return }
            guard let drawable = view.currentDrawable,
                  let passDescriptor = view.currentRenderPassDescriptor,
                  let commandQueue = commandQueue,
                  let commandBuffer = commandQueue.makeCommandBuffer() else { return }

            let renderEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDescriptor)
            let cameraSnapshot = camera.snapshot()

            if let renderEncoder = renderEncoder, let pipeline = pipeline, let sampler = sampler,
               let frame = frameStore.current() {
                uploadIfNeeded(frame)

                if let yTexture = yTexture, let uTexture = uTexture, let vTexture = vTexture {
                    var uniforms = Uniforms(
                        yaw: cameraSnapshot.yaw,
                        pitch: cameraSnapshot.pitch,
                        tanHalfFOVY: tan(cameraSnapshot.verticalFOV * 0.5),
                        aspect: Float(view.drawableSize.width / view.drawableSize.height)
                    )

                    renderEncoder.setRenderPipelineState(pipeline)
                    renderEncoder.setFragmentBytes(&uniforms,
                                                   length: MemoryLayout<Uniforms>.stride,
                                                   index: 0)
                    renderEncoder.setFragmentTexture(yTexture, index: 0)
                    renderEncoder.setFragmentTexture(uTexture, index: 1)
                    renderEncoder.setFragmentTexture(vTexture, index: 2)
                    renderEncoder.setFragmentSamplerState(sampler, index: 0)
                    renderEncoder.drawPrimitives(type: .triangle,
                                                 vertexStart: 0,
                                                 vertexCount: 3)
                }
            }

            renderEncoder?.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }

        // MARK: - Setup

        private func buildPipeline() {
            guard let device = device,
                  let library = try? device.makeLibrary(source: Self.shaderSource, options: nil),
                  let vertexFunction = library.makeFunction(name: "panorama_vertex"),
                  let fragmentFunction = library.makeFunction(name: "panorama_fragment") else {
                return
            }

            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = vertexFunction
            descriptor.fragmentFunction = fragmentFunction
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try? device.makeRenderPipelineState(descriptor: descriptor)

            let samplerDescriptor = MTLSamplerDescriptor()
            samplerDescriptor.minFilter = .linear
            samplerDescriptor.magFilter = .linear
            samplerDescriptor.mipFilter = .notMipmapped
            samplerDescriptor.sAddressMode = .repeat
            samplerDescriptor.tAddressMode = .clampToEdge
            sampler = device.makeSamplerState(descriptor: samplerDescriptor)
        }

        private func uploadIfNeeded(_ frame: VideoFrameStore.Snapshot) {
            guard frame.generation != uploadedGeneration else { return }
            uploadedGeneration = frame.generation

            let buffer = frame.buffer
            let width = Int(buffer.width)
            let height = Int(buffer.height)
            let chromaWidth = Int(buffer.chromaWidth)
            let chromaHeight = Int(buffer.chromaHeight)

            if yTexture?.width != width || yTexture?.height != height {
                yTexture = makeTexture(width: width, height: height)
            }
            if uTexture?.width != chromaWidth || uTexture?.height != chromaHeight {
                uTexture = makeTexture(width: chromaWidth, height: chromaHeight)
            }
            if vTexture?.width != chromaWidth || vTexture?.height != chromaHeight {
                vTexture = makeTexture(width: chromaWidth, height: chromaHeight)
            }

            let fullRegion = MTLRegionMake2D(0, 0, width, height)
            yTexture?.replace(region: fullRegion,
                              mipmapLevel: 0,
                              withBytes: buffer.dataY,
                              bytesPerRow: Int(buffer.strideY))

            let chromaRegion = MTLRegionMake2D(0, 0, chromaWidth, chromaHeight)
            uTexture?.replace(region: chromaRegion,
                              mipmapLevel: 0,
                              withBytes: buffer.dataU,
                              bytesPerRow: Int(buffer.strideU))
            vTexture?.replace(region: chromaRegion,
                              mipmapLevel: 0,
                              withBytes: buffer.dataV,
                              bytesPerRow: Int(buffer.strideV))
        }

        private func makeTexture(width: Int, height: Int) -> MTLTexture? {
            guard let device = device, width > 0, height > 0 else { return nil }
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .r8Unorm,
                width: width,
                height: height,
                mipmapped: false
            )
            descriptor.usage = .shaderRead
            return device.makeTexture(descriptor: descriptor)
        }
    }
}
