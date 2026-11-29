import Foundation
import AVFoundation

/// Quality tiers, stepped down as the device heats up.
enum QualityTier: Int, Comparable {
    case full, reduced, minimal, survival

    static func < (a: QualityTier, b: QualityTier) -> Bool { a.rawValue < b.rawValue }

    var label: String {
        switch self {
        case .full: return "画质：完整"
        case .reduced: return "画质：节能"
        case .minimal: return "画质：低"
        case .survival: return "设备过热，已关闭大部分效果"
        }
    }
    var frameRate: Int32 { self >= .minimal ? 24 : 30 }
    /// Run landmarks every N frames.
    var landmarkStride: Int { self >= .minimal ? 2 : 1 }
    var segmentationEnabled: Bool { self < .minimal }
    var smoothingEnabled: Bool { self < .survival }
    var warpEnabled: Bool { self < .survival }
}

/// Maps ProcessInfo.thermalState and the camera's systemPressureState to a tier.
final class ThermalGovernor {
    var onTierChange: ((QualityTier) -> Void)?
    private(set) var tier: QualityTier = .full

    private var observer: NSObjectProtocol?
    private var pressureObservation: NSKeyValueObservation?
    private var pressureTier: QualityTier = .full

    func start(device: AVCaptureDevice?) {
        observer = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.reevaluate() }

        pressureObservation = device?.observe(\.systemPressureState, options: [.new]) { [weak self] device, _ in
            DispatchQueue.main.async {
                self?.pressureTier = Self.tier(for: device.systemPressureState.level)
                self?.reevaluate()
            }
        }
        reevaluate()
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        pressureObservation = nil
    }

    private func reevaluate() {
        let next = max(Self.tier(for: ProcessInfo.processInfo.thermalState), pressureTier)
        guard next != tier else { return }
        tier = next
        onTierChange?(next)
    }

    static func tier(for state: ProcessInfo.ThermalState) -> QualityTier {
        switch state {
        case .nominal: return .full
        case .fair: return .reduced
        case .serious: return .minimal
        case .critical: return .survival
        @unknown default: return .reduced
        }
    }

    static func tier(for level: AVCaptureDevice.SystemPressureState.Level) -> QualityTier {
        switch level {
        case .nominal: return .full
        case .fair: return .reduced
        case .serious: return .minimal
        case .critical, .shutdown: return .survival
        default: return .reduced
        }
    }
}
