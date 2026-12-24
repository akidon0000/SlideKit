import Foundation

/// Constants shared by the presentation host and the smartphone remote.
public enum PointerService {
    /// The Bonjour service type the presentation app advertises.
    /// Add it to `NSBonjourServices` in the Info.plist of both apps.
    public static let bonjourType = "_slidekitptr._tcp"

    /// Bumped whenever ``PointerMessage`` changes incompatibly.
    public static let protocolVersion = 1
}

/// A message exchanged between the smartphone remote and the presentation host.
///
/// Every message is sent as one WebSocket text frame that holds the JSON form of the value.
public enum PointerMessage: Codable, Sendable, Equatable {
    // MARK: remote -> host

    /// Sent right after the connection opens.
    case hello(name: String, version: Int)
    /// The laser is shown while `on` is `true`.
    case laser(on: Bool)
    /// A relative movement, in radians of phone rotation.
    /// Positive `dx` moves the pointer right, positive `dy` moves it down.
    case move(dx: Double, dy: Double)
    /// Moves the pointer back to the center of the slide.
    case recenter
    /// Goes to the next phase or slide.
    case forward
    /// Goes to the previous phase or slide.
    case back

    // MARK: host -> remote

    /// The current slide, so the remote can show "3 / 12".
    case slideStatus(index: Int, count: Int)
}

extension PointerMessage {
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    public func encoded() throws -> Data {
        try Self.encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> PointerMessage {
        try decoder.decode(PointerMessage.self, from: data)
    }
}
