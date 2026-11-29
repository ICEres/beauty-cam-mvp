import AVFoundation

/// Records rendered frames and microphone audio to an HEVC .mov.
/// TODO (milestone 5):
/// - AVAssetWriterInputPixelBufferAdaptor fed from the RenderGraph output texture
/// - audio from AVCaptureAudioDataOutput; use capture timestamps for both tracks
/// - handle interruptions (calls, backgrounding) and finish the file cleanly
/// - save to the photo library
final class Recorder {
    private var writer: AVAssetWriter?

    func start(url: URL, width: Int, height: Int) throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        video.expectsMediaDataInRealTime = true
        if writer.canAdd(video) { writer.add(video) }
        self.writer = writer
    }

    func finish() async {
        await writer?.finishWriting()
        writer = nil
    }
}
