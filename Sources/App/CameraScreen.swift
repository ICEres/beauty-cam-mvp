import SwiftUI
import MetalKit

/// Main screen: live preview plus one slider per effect.
struct CameraScreen: View {
    @StateObject private var pipeline = CameraPipeline()

    var body: some View {
        ZStack(alignment: .bottom) {
            MetalPreview(pipeline: pipeline)
                .ignoresSafeArea()
            VStack(spacing: 8) {
                Text(pipeline.tierLabel).font(.caption).foregroundStyle(.secondary)
                slider("磨皮", value: $pipeline.params.smoothing)
                slider("美白", value: $pipeline.params.whitening)
                slider("滤镜", value: $pipeline.params.lutIntensity)
                slider("瘦脸", value: $pipeline.params.faceSlim)
                slider("大眼", value: $pipeline.params.eyeEnlarge)
            }
            .padding()
            .background(.ultraThinMaterial)
        }
        .task { await pipeline.start() }
        .onDisappear { pipeline.stop() }
    }

    private func slider(_ title: String, value: Binding<Float>) -> some View {
        HStack {
            Text(title).frame(width: 44, alignment: .leading)
            Slider(value: value, in: 0...1)
        }
    }
}

struct MetalPreview: UIViewRepresentable {
    let pipeline: CameraPipeline

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: pipeline.renderGraph.device)
        view.framebufferOnly = false
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 30
        view.delegate = pipeline.renderGraph
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}
}
