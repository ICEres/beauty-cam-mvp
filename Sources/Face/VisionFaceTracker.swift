import Vision
import CoreVideo

/// Fallback landmark source using Apple Vision (sparser 2D points).
/// Note: Vision results have changed between iOS releases; keep it as a reference path.
final class VisionFaceTracker: FaceLandmarkProvider {
    var onLandmarks: ((FaceLandmarks?) -> Void)?
    private let queue = DispatchQueue(label: "face.vision")
    private var busy = false
    private var smoother = LandmarkSmoother()

    func process(_ pixelBuffer: CVPixelBuffer, timestamp: TimeInterval) {
        guard !busy else { return } // drop frames instead of queueing
        busy = true
        queue.async { [self] in
            defer { busy = false }
            let request = VNDetectFaceLandmarksRequest()
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up)
            try? handler.perform([request])
            guard let face = request.results?.first, let all = face.landmarks?.allPoints else {
                onLandmarks?(nil)
                smoother.reset()
                return
            }
            let box = face.boundingBox
            let points = all.normalizedPoints.map { p in
                SIMD2(Float(box.minX + p.x * box.width), Float(1 - (box.minY + p.y * box.height)))
            }
            let yaw = face.yaw?.floatValue ?? 0
            onLandmarks?(FaceLandmarks(points: smoother.filter(points, t: timestamp), timestamp: timestamp, yaw: yaw))
        }
    }
}
