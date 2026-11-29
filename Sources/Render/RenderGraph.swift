import Metal
import MetalKit
import CoreVideo
import simd

/// Metal render chain: YUV→RGB → smoothing → whitening/LUT → warp → screen.
/// MVP runs it as a single fragment pass; split into passes (half-res guided filter,
/// LUT, mesh warp) as each effect gets its real implementation.
final class RenderGraph: NSObject, MTKViewDelegate {
    let device: MTLDevice
    var params = BeautyParams.default
    var tier: QualityTier = .full

    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private var textureCache: CVMetalTextureCache?
    private let lock = NSLock()
    private var latestFrame: CVPixelBuffer?
    private var latestFace: FaceLandmarks?
    private var personMask: CVPixelBuffer?

    init?(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device, let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "fullscreenVertex")
        desc.fragmentFunction = library.makeFunction(name: "beautyFragment")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: desc) else { return nil }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        super.init()
        CVMetalTextureCacheCreate(nil, nil, device, nil, &textureCache)
    }

    func enqueue(_ pixelBuffer: CVPixelBuffer) {
        lock.withLock { latestFrame = pixelBuffer }
    }

    func updateFace(_ face: FaceLandmarks?) {
        lock.withLock { latestFace = face }
    }

    func updatePersonMask(_ mask: CVPixelBuffer) {
        lock.withLock { personMask = mask }
        // TODO: bind the mask and fade warp weight to 0 outside the person.
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let (frame, face) = lock.withLock { (latestFrame, latestFace) }
        guard let frame,
              let luma = texture(frame, plane: 0, format: .r8Unorm),
              let chroma = texture(frame, plane: 1, format: .rg8Unorm),
              let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }

        var uniforms = makeUniforms(face: face, width: CVPixelBufferGetWidth(frame), height: CVPixelBufferGetHeight(frame))
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentTexture(luma, index: 0)
        encoder.setFragmentTexture(chroma, index: 1)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<ShaderUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }

    private func makeUniforms(face: FaceLandmarks?, width: Int, height: Int) -> ShaderUniforms {
        var u = ShaderUniforms()
        u.smoothing = tier.smoothingEnabled ? params.smoothing : 0
        u.whitening = params.whitening
        u.lutIntensity = params.lutIntensity
        u.texelSize = SIMD2(1 / Float(width), 1 / Float(height))
        if let face, tier.warpEnabled, let eyes = FaceRegions.eyeCenters(face) {
            // Reduce warping on side views to avoid visible distortion.
            let sideFactor = max(0, 1 - abs(face.yaw) / 0.6)
            u.hasFace = 1
            u.leftEye = eyes.left
            u.rightEye = eyes.right
            u.eyeRadius = simd_distance(eyes.left, eyes.right) * 0.35
            u.eyeEnlarge = params.eyeEnlarge * sideFactor
            u.faceSlim = params.faceSlim * sideFactor // TODO: jawline warp in shader
        }
        return u
    }

    private func texture(_ buffer: CVPixelBuffer, plane: Int, format: MTLPixelFormat) -> MTLTexture? {
        guard let cache = textureCache else { return nil }
        var cvTexture: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, buffer, nil, format,
            CVPixelBufferGetWidthOfPlane(buffer, plane),
            CVPixelBufferGetHeightOfPlane(buffer, plane),
            plane, &cvTexture)
        return cvTexture.flatMap(CVMetalTextureGetTexture)
    }
}

/// Landmark index helpers. Indices differ per provider; fill in per model.
enum FaceRegions {
    /// MediaPipe Face Mesh eye-corner indices (left: 33/133, right: 362/263).
    static func eyeCenters(_ face: FaceLandmarks) -> (left: SIMD2<Float>, right: SIMD2<Float>)? {
        let p = face.points
        guard p.count >= 468 else { return nil } // TODO: Vision index mapping
        return ((p[33] + p[133]) / 2, (p[362] + p[263]) / 2)
    }
}
