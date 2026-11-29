import Foundation

/// One Euro filter (Casiez et al. 2012): smooths jitter at rest, follows fast motion.
struct OneEuroFilter {
    var minCutoff: Double = 1.0
    var beta: Double = 0.01
    var derivativeCutoff: Double = 1.0

    private var lastValue: Double?
    private var lastDerivative: Double = 0
    private var lastTime: TimeInterval?

    init(minCutoff: Double = 1.0, beta: Double = 0.01, derivativeCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.derivativeCutoff = derivativeCutoff
    }

    mutating func filter(_ value: Double, t: TimeInterval) -> Double {
        guard let prev = lastValue, let prevTime = lastTime, t > prevTime else {
            lastValue = value
            lastTime = t
            return value
        }
        let dt = t - prevTime
        let derivative = (value - prev) / dt
        let smoothedDerivative = Self.lerp(lastDerivative, derivative, alpha: Self.alpha(cutoff: derivativeCutoff, dt: dt))
        let cutoff = minCutoff + beta * abs(smoothedDerivative)
        let result = Self.lerp(prev, value, alpha: Self.alpha(cutoff: cutoff, dt: dt))
        lastValue = result
        lastDerivative = smoothedDerivative
        lastTime = t
        return result
    }

    mutating func reset() {
        lastValue = nil
        lastTime = nil
        lastDerivative = 0
    }

    private static func alpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1.0 / (2 * Double.pi * cutoff)
        return 1.0 / (1.0 + tau / dt)
    }

    private static func lerp(_ a: Double, _ b: Double, alpha: Double) -> Double {
        a + alpha * (b - a)
    }
}

/// Applies an independent One Euro filter to every landmark coordinate.
struct LandmarkSmoother {
    private var filters: [OneEuroFilter] = []

    mutating func filter(_ points: [SIMD2<Float>], t: TimeInterval) -> [SIMD2<Float>] {
        if filters.count != points.count * 2 {
            filters = Array(repeating: OneEuroFilter(), count: points.count * 2)
        }
        return points.enumerated().map { i, p in
            SIMD2(Float(filters[2 * i].filter(Double(p.x), t: t)),
                  Float(filters[2 * i + 1].filter(Double(p.y), t: t)))
        }
    }

    mutating func reset() { filters.removeAll() }
}
