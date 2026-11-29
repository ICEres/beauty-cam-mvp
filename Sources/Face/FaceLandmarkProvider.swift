import CoreVideo
import simd

/// One tracked face in normalized image coordinates (0...1, origin top-left).
struct FaceLandmarks {
    var points: [SIMD2<Float>]
    var timestamp: TimeInterval
    /// Rough head yaw in radians, used to reduce warping on side views.
    var yaw: Float
}

/// Any landmark source. Keep the pipeline behind this protocol so the model can be
/// swapped (MediaPipe, Vision, an open model such as PFLD) if licensing requires it.
protocol FaceLandmarkProvider: AnyObject {
    var onLandmarks: ((FaceLandmarks?) -> Void)? { get set }
    /// Non-blocking. Results arrive through `onLandmarks`.
    func process(_ pixelBuffer: CVPixelBuffer, timestamp: TimeInterval)
}
