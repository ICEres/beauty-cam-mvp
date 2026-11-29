import Foundation
import CoreVideo
import Combine

/// Wires capture, face tracking, segmentation, rendering and thermal control together.
/// UI state lives on the main actor; per-frame work stays on the capture queue
/// (never hop to main per frame).
final class CameraPipeline: ObservableObject {
    @Published var params = BeautyParams.default {
        didSet { renderGraph.params = params }
    }
    @Published private(set) var tierLabel = QualityTier.full.label

    let renderGraph: RenderGraph
    private let capture = CaptureService()
    private let faceTracker: FaceLandmarkProvider
    private let segmenter = PersonSegmenter()
    private let thermal = ThermalGovernor()

    // Touched only on the capture queue.
    private var frameIndex = 0
    private var frameTier: QualityTier = .full
    private let tierLock = NSLock()

    init() {
        guard let graph = RenderGraph() else { fatalError("Metal is not available") }
        renderGraph = graph
        // Swap providers here; the rest of the pipeline only sees the protocol.
        #if canImport(MediaPipeTasksVision)
        faceTracker = MediaPipeFaceTracker()
        #else
        faceTracker = VisionFaceTracker()
        #endif
        renderGraph.params = params

        thermal.onTierChange = { [weak self] tier in self?.apply(tier) }
        faceTracker.onLandmarks = { [weak graph] face in graph?.updateFace(face) }
    }

    @MainActor
    func start() async {
        guard await capture.requestAccess() else { return }
        capture.onFrame = { [weak self] pixelBuffer, timestamp in
            self?.handle(pixelBuffer, timestamp: timestamp)
        }
        thermal.start(device: capture.device)
        capture.start()
    }

    func stop() {
        capture.stop()
        thermal.stop()
    }

    /// Runs on the capture queue for every frame.
    private func handle(_ pixelBuffer: CVPixelBuffer, timestamp: TimeInterval) {
        frameIndex &+= 1
        let tier = tierLock.withLock { frameTier }
        if frameIndex % tier.landmarkStride == 0 {
            faceTracker.process(pixelBuffer, timestamp: timestamp)
        }
        // TODO: move segmentation to its own queue so it never blocks capture.
        if tier.segmentationEnabled, frameIndex % 3 == 0, let mask = segmenter.mask(for: pixelBuffer) {
            renderGraph.updatePersonMask(mask)
        }
        renderGraph.enqueue(pixelBuffer)
    }

    /// Called on the main queue by ThermalGovernor.
    private func apply(_ tier: QualityTier) {
        tierLock.withLock { frameTier = tier }
        tierLabel = tier.label
        renderGraph.tier = tier
        capture.setFrameRate(tier.frameRate)
    }
}
