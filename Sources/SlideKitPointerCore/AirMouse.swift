import Foundation

/// A tiny 3D vector, so the pointer math has no dependency on Core Motion or simd
/// and can be unit tested on any platform.
public struct Vector3: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public static func + (l: Vector3, r: Vector3) -> Vector3 { Vector3(x: l.x + r.x, y: l.y + r.y, z: l.z + r.z) }
    public static func - (l: Vector3, r: Vector3) -> Vector3 { Vector3(x: l.x - r.x, y: l.y - r.y, z: l.z - r.z) }
    public static func * (l: Vector3, r: Double) -> Vector3 { Vector3(x: l.x * r, y: l.y * r, z: l.z * r) }
    public static prefix func - (v: Vector3) -> Vector3 { Vector3(x: -v.x, y: -v.y, z: -v.z) }

    public func dot(_ o: Vector3) -> Double { x * o.x + y * o.y + z * o.z }

    public func cross(_ o: Vector3) -> Vector3 {
        Vector3(x: y * o.z - z * o.y, y: z * o.x - x * o.z, z: x * o.y - y * o.x)
    }

    public var length: Double { dot(self).squareRoot() }

    public var normalized: Vector3 {
        let l = length
        return l > 0 ? self * (1 / l) : self
    }
}

/// Turns gyroscope readings into relative pointer movement, like an air mouse.
///
/// There is no calibration of the screen corners. The pointer only moves by how much
/// the phone turned since the last sample:
/// - turning left or right around the vertical axis (yaw) moves it horizontally,
/// - tilting up or down around the horizontal axis (pitch) moves it vertically.
///
/// Because the axes come from gravity, the result does not depend on how the phone
/// is rolled in the hand. Both "remote style" (screen up, top of the phone pointing
/// at the screen) and "camera style" (phone upright, back pointing at the screen) work.
public enum AirMouse {
    /// The two directions the phone may be pointing in, in the device frame of Core Motion.
    public enum PointingAxis: Sendable, Equatable {
        /// The top edge of the phone (+y).
        case top
        /// The back of the phone, where the camera is (-z).
        case back

        var vector: Vector3 {
            switch self {
            case .top: Vector3(x: 0, y: 1, z: 0)
            case .back: Vector3(x: 0, y: 0, z: -1)
            }
        }
    }

    /// Picks the pointing direction that is closest to horizontal.
    public static func pointingAxis(gravity: Vector3) -> PointingAxis {
        let up = (-gravity).normalized
        let top = abs(PointingAxis.top.vector.dot(up))
        let back = abs(PointingAxis.back.vector.dot(up))
        return top <= back ? .top : .back
    }

    /// Converts one gyroscope sample into a pointer movement.
    ///
    /// - Parameters:
    ///   - rotationRate: `CMDeviceMotion.rotationRate`, in radians per second, device frame.
    ///   - gravity: `CMDeviceMotion.gravity`, device frame, pointing toward the ground.
    ///   - dt: Seconds since the previous sample.
    /// - Returns: The movement in radians. Positive `dx` is right, positive `dy` is down.
    public static func delta(rotationRate: Vector3, gravity: Vector3, dt: Double) -> (dx: Double, dy: Double) {
        guard gravity.length > 0.1, dt > 0 else { return (0, 0) }
        let up = (-gravity).normalized
        let forward = pointingAxis(gravity: gravity).vector
        // Right-hand rule: positive rotation around `up` turns the pointing direction left.
        let yawRate = rotationRate.dot(up)
        // `right` is horizontal and perpendicular to where the phone points.
        // Positive rotation around `right` tilts the pointing direction up.
        let right = forward.cross(up).normalized
        let pitchRate = rotationRate.dot(right)
        return (dx: -yawRate * dt, dy: -pitchRate * dt)
    }
}
