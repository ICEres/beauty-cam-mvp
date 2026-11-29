import Foundation

/// User-facing effect strengths, 0...1. Defaults are low on purpose ("too fake" is a top complaint).
struct BeautyParams: Equatable {
    var smoothing: Float
    var whitening: Float
    var lutIntensity: Float
    var faceSlim: Float
    var eyeEnlarge: Float

    static let `default` = BeautyParams(smoothing: 0.3, whitening: 0.3, lutIntensity: 0.0, faceSlim: 0.2, eyeEnlarge: 0.2)
}

/// Mirrors the `Uniforms` struct in Shaders.metal. Keep field order and types in sync.
struct ShaderUniforms {
    var smoothing: Float = 0
    var whitening: Float = 0
    var lutIntensity: Float = 0
    var eyeEnlarge: Float = 0
    var faceSlim: Float = 0
    var hasFace: UInt32 = 0
    var leftEye: SIMD2<Float> = .zero
    var rightEye: SIMD2<Float> = .zero
    var eyeRadius: Float = 0
    var texelSize: SIMD2<Float> = .zero
}
