import Vision
import CoreVideo

/// Person mask from Vision, used only to keep warping off the background.
final class PersonSegmenter {
    private let request: VNGeneratePersonSegmentationRequest = {
        let r = VNGeneratePersonSegmentationRequest()
        r.qualityLevel = .balanced
        r.outputPixelFormat = kCVPixelFormatType_OneComponent8
        return r
    }()

    /// Synchronous; call it every few frames, not every frame.
    func mask(for pixelBuffer: CVPixelBuffer) -> CVPixelBuffer? {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up)
        try? handler.perform([request])
        return request.results?.first?.pixelBuffer
    }
}
