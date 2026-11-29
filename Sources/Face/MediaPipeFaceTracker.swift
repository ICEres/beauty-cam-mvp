#if canImport(MediaPipeTasksVision)
import MediaPipeTasksVision
import CoreVideo

/// MediaPipe Face Landmarker in live-stream mode.
/// Model file: Resources/Models/face_landmarker.task (not committed; check its license).
final class MediaPipeFaceTracker: NSObject, FaceLandmarkProvider {
    var onLandmarks: ((FaceLandmarks?) -> Void)?
    private var landmarker: FaceLandmarker?
    private var smoother = LandmarkSmoother()

    override init() {
        super.init()
        guard let path = Bundle.main.path(forResource: "face_landmarker", ofType: "task") else { return }
        let options = FaceLandmarkerOptions()
        options.baseOptions.modelAssetPath = path
        options.runningMode = .liveStream
        options.numFaces = 1
        options.faceLandmarkerLiveStreamDelegate = self
        landmarker = try? FaceLandmarker(options: options)
    }

    func process(_ pixelBuffer: CVPixelBuffer, timestamp: TimeInterval) {
        guard let landmarker, let image = try? MPImage(pixelBuffer: pixelBuffer) else { return }
        try? landmarker.detectAsync(image: image, timestampInMilliseconds: Int(timestamp * 1000))
    }
}

extension MediaPipeFaceTracker: FaceLandmarkerLiveStreamDelegate {
    func faceLandmarker(_ faceLandmarker: FaceLandmarker,
                        didFinishDetection result: FaceLandmarkerResult?,
                        timestampInMilliseconds: Int,
                        error: Error?) {
        guard let face = result?.faceLandmarks.first else {
            onLandmarks?(nil)
            smoother.reset()
            return
        }
        let t = TimeInterval(timestampInMilliseconds) / 1000
        let raw = face.map { SIMD2(Float($0.x), Float($0.y)) }
        // TODO: derive yaw from the facial transformation matrix.
        onLandmarks?(FaceLandmarks(points: smoother.filter(raw, t: t), timestamp: t, yaw: 0))
    }
}
#endif
