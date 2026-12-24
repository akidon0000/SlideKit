import Foundation

/// The 1€ filter (Casiez et al., CHI 2012): strong smoothing when the hand is almost
/// still, so hand tremor does not shake the laser, and little lag when it moves fast.
public struct OneEuroFilter: Sendable {
    /// Cutoff frequency at rest, in Hz. Lower means steadier but laggier.
    public var minCutoff: Double
    /// How fast the cutoff rises with speed. Higher means less lag on quick moves.
    public var beta: Double
    /// Cutoff frequency used for the speed estimate, in Hz.
    public var derivativeCutoff: Double

    private var lastValue: Double?
    private var lastDerivative: Double = 0
    private var lastTime: Double?

    public init(minCutoff: Double = 1.0, beta: Double = 0.02, derivativeCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.derivativeCutoff = derivativeCutoff
    }

    public mutating func reset() {
        lastValue = nil
        lastTime = nil
        lastDerivative = 0
    }

    /// Filters `value` sampled at `time` (seconds, monotonically increasing).
    public mutating func filter(_ value: Double, at time: Double) -> Double {
        guard let previous = lastValue, let previousTime = lastTime, time > previousTime else {
            lastValue = value
            lastTime = time
            return value
        }
        let dt = time - previousTime
        let derivative = (value - previous) / dt
        let smoothedDerivative = Self.lowPass(derivative, previous: lastDerivative, alpha: Self.alpha(cutoff: derivativeCutoff, dt: dt))
        let cutoff = minCutoff + beta * abs(smoothedDerivative)
        let result = Self.lowPass(value, previous: previous, alpha: Self.alpha(cutoff: cutoff, dt: dt))
        lastValue = result
        lastDerivative = smoothedDerivative
        lastTime = time
        return result
    }

    private static func alpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1 / (2 * Double.pi * cutoff)
        return 1 / (1 + tau / dt)
    }

    private static func lowPass(_ value: Double, previous: Double, alpha: Double) -> Double {
        alpha * value + (1 - alpha) * previous
    }
}
