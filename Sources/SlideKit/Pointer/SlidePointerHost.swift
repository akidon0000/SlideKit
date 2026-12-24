//
//  SlidePointerHost.swift
//
//  Receives a smartphone laser pointer over the local network.
//

#if canImport(Network)
import Foundation
import Network
import SlideKitPointerCore
import SwiftUI

/// Advertises the presentation on the local network (Bonjour) and moves a laser pointer
/// with the movements a smartphone remote sends.
///
/// The remote only sends how much the phone turned, so there is no need to calibrate
/// the corners of the screen: the pointer moves relative to where it already is.
/// Messages travel as WebSocket frames over TCP with Nagle's algorithm turned off.
///
/// ```swift
/// static let pointerHost = SlidePointerHost(slideIndexController: slideIndexController)
///
/// SlideRouterView(slideIndexController: slideIndexController)
///     .slidePointer(Self.pointerHost)
///     .onAppear { Self.pointerHost.start() }
/// ```
///
/// Apps that use it need `NSLocalNetworkUsageDescription` and
/// `NSBonjourServices` = `_slidekitptr._tcp` in the Info.plist, and on macOS the
/// `com.apple.security.network.server` sandbox entitlement.
@MainActor
public final class SlidePointerHost: ObservableObject {

    public enum State: Equatable, Sendable {
        case stopped
        case waiting
        case connected(deviceName: String)
        case failed(String)
    }

    /// The pointer position, normalized to the slide: (0, 0) is top left, (1, 1) is bottom right.
    @Published public private(set) var position = CGPoint(x: 0.5, y: 0.5)

    /// Whether the laser is shown. It is shown only while the button on the phone is held.
    @Published public private(set) var isLaserOn = false

    @Published public private(set) var state: State = .stopped

    /// Slide widths per radian of phone rotation.
    public var gain: Double {
        get { integrator.gain }
        set { integrator.gain = newValue }
    }

    private let serviceName: String?
    private weak var slideIndexController: SlideIndexController?
    private var integrator: PointerIntegrator
    private var listener: NWListener?
    private var connection: NWConnection?

    /// - Parameters:
    ///   - slideIndexController: When given, the remote's forward and back buttons move the slides.
    ///   - slideSize: Used to keep horizontal and vertical speed the same.
    ///   - serviceName: The name shown on the phone. `nil` uses the computer's name.
    ///   - gain: Slide widths per radian of phone rotation.
    public init(
        slideIndexController: SlideIndexController? = nil,
        slideSize: CGSize = SlideSize.standard16_9,
        serviceName: String? = nil,
        gain: Double = 2.0
    ) {
        self.slideIndexController = slideIndexController
        self.serviceName = serviceName
        self.integrator = PointerIntegrator(
            gain: gain,
            aspectRatio: slideSize.height > 0 ? slideSize.width / slideSize.height : 16.0 / 9.0
        )
    }

    /// Starts advertising. Calling it again while running does nothing.
    public func start() {
        guard listener == nil else { return }
        do {
            let listener = try NWListener(using: Self.parameters())
            listener.service = NWListener.Service(name: serviceName, type: PointerService.bonjourType)
            listener.stateUpdateHandler = { [weak self] newState in
                let event: ListenerEvent
                switch newState {
                case .failed(let error): event = .failed(error.localizedDescription)
                case .cancelled: event = .cancelled
                default: return
                }
                MainActor.assumeIsolated {
                    self?.listenerStateChanged(event)
                }
            }
            listener.newConnectionHandler = { [weak self] newConnection in
                MainActor.assumeIsolated {
                    self?.accept(newConnection)
                }
            }
            // Callbacks run on the main queue, so `assumeIsolated` above holds.
            listener.start(queue: .main)
            self.listener = listener
            state = .waiting
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    public func stop() {
        connection?.cancel()
        connection = nil
        listener?.cancel()
        listener = nil
        isLaserOn = false
        state = .stopped
    }

    // MARK: - Network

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

    private enum ListenerEvent: Sendable {
        case failed(String)
        case cancelled
    }

    private func listenerStateChanged(_ event: ListenerEvent) {
        switch event {
        case .failed(let message):
            state = .failed(message)
            listener?.cancel()
            listener = nil
        case .cancelled:
            if case .failed = state { return }
            state = .stopped
        }
    }

    private func accept(_ newConnection: NWConnection) {
        // One remote at a time: the newest one wins.
        connection?.cancel()
        connection = newConnection
        isLaserOn = false
        newConnection.stateUpdateHandler = { [weak self, weak newConnection] connectionState in
            let isReady: Bool
            switch connectionState {
            case .ready: isReady = true
            case .failed, .cancelled: isReady = false
            default: return
            }
            MainActor.assumeIsolated {
                guard let self, let newConnection, self.connection === newConnection else { return }
                if isReady {
                    self.sendSlideStatus()
                } else {
                    self.connection = nil
                    self.isLaserOn = false
                    if self.listener != nil { self.state = .waiting }
                }
            }
        }
        newConnection.start(queue: .main)
        receive(on: newConnection)
    }

    private func receive(on connection: NWConnection) {
        connection.receiveMessage { [weak self, weak connection] content, _, _, error in
            let shouldContinue = error == nil
            MainActor.assumeIsolated {
                guard let self, let connection, self.connection === connection else { return }
                if let content, let message = try? PointerMessage.decode(content) {
                    self.handle(message)
                }
                if shouldContinue {
                    self.receive(on: connection)
                }
            }
        }
    }

    private func handle(_ message: PointerMessage) {
        switch message {
        case .hello(let name, _):
            state = .connected(deviceName: name)
        case .laser(let on):
            isLaserOn = on
        case .move(let dx, let dy):
            integrator.apply(dx: dx, dy: dy)
            position = CGPoint(x: integrator.x, y: integrator.y)
        case .recenter:
            integrator.recenter()
            position = CGPoint(x: integrator.x, y: integrator.y)
        case .forward:
            slideIndexController?.forward()
            sendSlideStatus()
        case .back:
            slideIndexController?.back()
            sendSlideStatus()
        case .slideStatus:
            break
        }
    }

    private func sendSlideStatus() {
        guard let slideIndexController else { return }
        send(.slideStatus(index: slideIndexController.currentIndex, count: slideIndexController.slides.count))
    }

    private func send(_ message: PointerMessage) {
        guard let connection, let data = try? message.encoded() else { return }
        let metadata = NWProtocolWebSocket.Metadata(opcode: .text)
        let context = NWConnection.ContentContext(identifier: "pointer", metadata: [metadata])
        connection.send(content: data, contentContext: context, isComplete: true, completion: .idempotent)
    }
}
#endif
