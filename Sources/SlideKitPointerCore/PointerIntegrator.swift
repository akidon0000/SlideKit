import Foundation

/// Keeps the pointer position on the host and applies relative movements to it.
///
/// The position is normalized: (0, 0) is the top left of the slide and (1, 1) the bottom right.
public struct PointerIntegrator: Sendable, Equatable {
    /// Slide widths per radian of phone rotation. 2.0 means turning the phone
    /// about 29 degrees sweeps the whole width.
    public var gain: Double
    /// Width divided by height of the slide, so the same rotation moves the same
    /// distance on screen horizontally and vertically.
    public var aspectRatio: Double

    public private(set) var x: Double = 0.5
    public private(set) var y: Double = 0.5

    public init(gain: Double = 2.0, aspectRatio: Double = 16.0 / 9.0) {
        self.gain = gain
        self.aspectRatio = aspectRatio
    }

    public mutating func apply(dx: Double, dy: Double) {
        guard dx.isFinite, dy.isFinite else { return }
        x = min(max(x + dx * gain, 0), 1)
        y = min(max(y + dy * gain * aspectRatio, 0), 1)
    }

    public mutating func recenter() {
        x = 0.5
        y = 0.5
    }
}
