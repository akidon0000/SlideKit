//
//  PointerRemoteClient.swift
//
//  The smartphone side: finds the presentation with Bonjour and sends gyro movements.
//

#if os(iOS)
import CoreMotion
import Foundation
import Network
import SlideKitPointerCore
import UIKit

/// A presentation that is advertising itself on the local network.
public struct PointerHostEndpoint: Identifiable, Hashable, Sendable {
    public let endpoint: NWEndpoint
    public var id: String { "\(endpoint)" }

    public var name: String {
        if case .service(let name, _, _, _) = endpoint { return name }
        return "\(endpoint)"
    }
}

/// Finds presentations, connects to one, and streams the phone's rotation to it
/// while the laser is on.
@MainActor
public final class PointerRemoteClient: ObservableObject {

    public enum State: Equatable, Sendable {
        case idle
        case connecting(String)
        case connected(String)
        case failed(String)
    }

    @Published public private(set) var hosts: [PointerHostEndpoint] = []
    @Published public private(set) var state: State = .idle
    @Published public private(set) var isLaserOn = false
    /// "3 / 12" as two numbers, or `nil` until the host tells us.
    @Published public private(set) var slideStatus: (index: Int, count: Int)?

    /// Multiplies every movement. 1.0 is the host's default speed.
    @Published public var sensitivity: Double = 1.0

    private var browser: NWBrowser?
    private var connection: NWConnection?
    private let motion = CMMotionManager()
    private var lastTimestamp: TimeInterval?
    private var yaw = 0.0
    private var pitch = 0.0
    private var sentYaw = 0.0
    private var sentPitch = 0.0
    private var yawFilter = OneEuroFilter()
    private var pitchFilter = OneEuroFilter()

    /// The motion sampling rate. 100 Hz keeps the pointer close to the hand.
    public var sampleRate: Double = 100

    public init() {}

    public var isGyroAvailable: Bool { motion.isDeviceMotionAvailable }

    // MARK: Discovery

    public func startBrowsing() {
        guard browser == nil else { return }
        let browser = NWBrowser(
            for: .bonjour(type: PointerService.bonjourType, domain: nil),
            using: Self.parameters()
        )
        // Callbacks run on the main queue, so `assumeIsolated` holds. Only Sendable values
        // cross into the main actor.
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let found = results
                .map { PointerHostEndpoint(endpoint: $0.endpoint) }
                .sorted { $0.name < $1.name }
            MainActor.assumeIsolated {
                self?.hosts = found
            }
        }
        browser.stateUpdateHandler = { [weak self] newState in
            guard case .failed(let error) = newState else { return }
            let message = error.localizedDescription
            MainActor.assumeIsolated {
                self?.state = .failed(message)
                self?.browser?.cancel()
                self?.browser = nil
            }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    public func stopBrowsing() {
        browser?.cancel()
        browser = nil
    }

    // MARK: Connection

    public func connect(to host: PointerHostEndpoint) {
        disconnect()
        let connection = NWConnection(to: host.endpoint, using: Self.parameters())
        self.connection = connection
        state = .connecting(host.name)
        let hostName = host.name
        connection.stateUpdateHandler = { [weak self, weak connection] newState in
            let event: ConnectionEvent
            switch newState {
            case .ready: event = .ready
            case .failed(let error): event = .failed(error.localizedDescription)
            case .cancelled: event = .cancelled
            default: return
            }
            MainActor.assumeIsolated {
                guard let self, let connection, self.connection === connection else { return }
                switch event {
                case .ready:
                    self.state = .connected(hostName)
                    self.send(.hello(name: UIDevice.current.name, version: PointerService.protocolVersion))
                case .failed(let message):
                    self.state = .failed(message)
                    self.teardown()
                case .cancelled:
                    self.teardown()
                }
            }
        }
        connection.start(queue: .main)
        receive(on: connection)
    }

    public func disconnect() {
        setLaser(false)
        connection?.cancel()
        teardown()
        state = .idle
    }

    private func teardown() {
        stopMotion()
        connection = nil
        isLaserOn = false
        slideStatus = nil
    }

    private enum ConnectionEvent: Sendable {
        case ready
        case failed(String)
        case cancelled
    }

    private func receive(on connection: NWConnection) {
        connection.receiveMessage { [weak self, weak connection] content, _, _, error in
            let shouldContinue = error == nil
            MainActor.assumeIsolated {
                guard let self, let connection, self.connection === connection else { return }
                if let content, case .slideStatus(let index, let count)? = try? PointerMessage.decode(content) {
                    self.slideStatus = (index, count)
                }
                if shouldContinue {
                    self.receive(on: connection)
                }
            }
        }
    }

    // MARK: Commands

    /// Shows the laser and starts streaming movements, or hides it and stops.
    public func setLaser(_ on: Bool) {
        guard on != isLaserOn else { return }
        isLaserOn = on
        send(.laser(on: on))
        if on { startMotion() } else { stopMotion() }
    }

    public func recenter() { send(.recenter) }
    public func forward() { send(.forward) }
    public func back() { send(.back) }

    private func send(_ message: PointerMessage) {
        guard let connection, let data = try? message.encoded() else { return }
        let metadata = NWProtocolWebSocket.Metadata(opcode: .text)
        let context = NWConnection.ContentContext(identifier: "pointer", metadata: [metadata])
        connection.send(content: data, contentContext: context, isComplete: true, completion: .idempotent)
    }

    // MARK: Motion

    private func startMotion() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        lastTimestamp = nil
        yaw = 0; pitch = 0; sentYaw = 0; sentPitch = 0
        yawFilter.reset()
        pitchFilter.reset()
        motion.deviceMotionUpdateInterval = 1 / sampleRate
        motion.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] deviceMotion, _ in
            guard let deviceMotion else { return }
            // Copy plain values out of CMDeviceMotion before entering the main actor.
            let sample = MotionSample(
                time: deviceMotion.timestamp,
                rotationRate: Vector3(x: deviceMotion.rotationRate.x, y: deviceMotion.rotationRate.y, z: deviceMotion.rotationRate.z),
                gravity: Vector3(x: deviceMotion.gravity.x, y: deviceMotion.gravity.y, z: deviceMotion.gravity.z)
            )
            MainActor.assumeIsolated {
                self?.handle(sample)
            }
        }
    }

    private func stopMotion() {
        if motion.isDeviceMotionActive {
            motion.stopDeviceMotionUpdates()
        }
    }

    private struct MotionSample: Sendable {
        let time: TimeInterval
        let rotationRate: Vector3
        let gravity: Vector3
    }

    private func handle(_ sample: MotionSample) {
        let time = sample.time
        defer { lastTimestamp = time }
        guard let lastTimestamp else { return }
        let dt = min(time - lastTimestamp, 0.1)

        let delta = AirMouse.delta(rotationRate: sample.rotationRate, gravity: sample.gravity, dt: dt)
        // Integrate the angle, smooth it with the 1€ filter, and send only the change of the
        // smoothed angle. Tremor is filtered out while quick sweeps keep up with the hand.
        yaw += delta.dx
        pitch += delta.dy
        let smoothYaw = yawFilter.filter(yaw, at: time)
        let smoothPitch = pitchFilter.filter(pitch, at: time)
        let dx = (smoothYaw - sentYaw) * sensitivity
        let dy = (smoothPitch - sentPitch) * sensitivity
        sentYaw = smoothYaw
        sentPitch = smoothPitch
        guard abs(dx) + abs(dy) > 1e-5 else { return }
        send(.move(dx: dx, dy: dy))
    }

    static func parameters() -> NWParameters {
        let parameters = NWParameters.tcp
        if let tcp = parameters.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options {
            tcp.noDelay = true
        }
        let webSocket = NWProtocolWebSocket.Options()
        webSocket.autoReplyPing = true
        parameters.defaultProtocolStack.applicationProtocols.insert(webSocket, at: 0)
        parameters.includePeerToPeer = true
        return parameters
    }
}
#endif
