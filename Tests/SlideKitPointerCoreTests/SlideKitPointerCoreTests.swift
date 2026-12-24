import Foundation
import Testing
@testable import SlideKitPointerCore

struct AirMouseTests {
    // Remote style: phone flat, screen up, top edge pointing at the screen.
    let flat = Vector3(x: 0, y: 0, z: -1)
    // Camera style: phone upright facing you, back pointing at the screen.
    let upright = Vector3(x: 0, y: -1, z: 0)

    @Test func picksTopEdgeWhenFlat() {
        #expect(AirMouse.pointingAxis(gravity: flat) == .top)
    }

    @Test func picksBackWhenUpright() {
        #expect(AirMouse.pointingAxis(gravity: upright) == .back)
    }

    @Test func turningRightMovesRightWhenFlat() {
        // Turning right (clockwise seen from above) is a negative rotation around up (+z).
        let d = AirMouse.delta(rotationRate: Vector3(x: 0, y: 0, z: -1), gravity: flat, dt: 0.01)
        #expect(d.dx > 0)
        #expect(abs(d.dy) < 1e-9)
    }

    @Test func tiltingUpMovesUpWhenFlat() {
        // Lifting the top edge is a positive rotation around the device x axis.
        let d = AirMouse.delta(rotationRate: Vector3(x: 1, y: 0, z: 0), gravity: flat, dt: 0.01)
        #expect(d.dy < 0)
        #expect(abs(d.dx) < 1e-9)
    }

    @Test func turningRightMovesRightWhenUpright() {
        // Upright, up is the device +y axis.
        let d = AirMouse.delta(rotationRate: Vector3(x: 0, y: -1, z: 0), gravity: upright, dt: 0.01)
        #expect(d.dx > 0)
    }

    @Test func tiltingUpMovesUpWhenUpright() {
        // Tilting the back up toward the ceiling is a positive rotation around device x.
        let d = AirMouse.delta(rotationRate: Vector3(x: 1, y: 0, z: 0), gravity: upright, dt: 0.01)
        #expect(d.dy < 0)
    }

    @Test func rollDoesNotMoveThePointerWhenFlat() {
        // Rolling around the pointing axis (+y) should not move the laser.
        let d = AirMouse.delta(rotationRate: Vector3(x: 0, y: 1, z: 0), gravity: flat, dt: 0.01)
        #expect(abs(d.dx) < 1e-9)
        #expect(abs(d.dy) < 1e-9)
    }

    @Test func ignoresMissingGravity() {
        let d = AirMouse.delta(rotationRate: Vector3(x: 1, y: 1, z: 1), gravity: Vector3(x: 0, y: 0, z: 0), dt: 0.01)
        #expect(d.dx == 0 && d.dy == 0)
    }
}

struct PointerIntegratorTests {
    @Test func startsCenteredAndClamps() {
        var integrator = PointerIntegrator(gain: 2, aspectRatio: 16.0 / 9.0)
        #expect(integrator.x == 0.5 && integrator.y == 0.5)
        integrator.apply(dx: 0.1, dy: 0)
        #expect(abs(integrator.x - 0.7) < 1e-9)
        integrator.apply(dx: 10, dy: -10)
        #expect(integrator.x == 1 && integrator.y == 0)
        integrator.recenter()
        #expect(integrator.x == 0.5 && integrator.y == 0.5)
    }

    @Test func verticalUsesAspectRatio() {
        var integrator = PointerIntegrator(gain: 1, aspectRatio: 2)
        integrator.apply(dx: 0, dy: 0.1)
        #expect(abs(integrator.y - 0.7) < 1e-9)
    }

    @Test func ignoresNonFiniteInput() {
        var integrator = PointerIntegrator()
        integrator.apply(dx: .nan, dy: .infinity)
        #expect(integrator.x == 0.5 && integrator.y == 0.5)
    }
}

struct OneEuroFilterTests {
    @Test func constantInputStaysConstant() {
        var filter = OneEuroFilter()
        for i in 0..<100 {
            #expect(abs(filter.filter(3, at: Double(i) / 100) - 3) < 1e-9)
        }
    }

    @Test func smoothsJitter() {
        var filter = OneEuroFilter()
        var maxOutput = 0.0
        for i in 0..<200 {
            let noisy = i.isMultiple(of: 2) ? 0.01 : -0.01
            maxOutput = max(maxOutput, abs(filter.filter(noisy, at: Double(i) / 100)))
        }
        #expect(maxOutput <= 0.01)
    }
}

struct PointerMessageTests {
    @Test func roundTrips() throws {
        let messages: [PointerMessage] = [
            .hello(name: "iPhone", version: PointerService.protocolVersion),
            .laser(on: true),
            .move(dx: 0.01, dy: -0.02),
            .recenter, .forward, .back,
            .slideStatus(index: 2, count: 10),
        ]
        for message in messages {
            #expect(try PointerMessage.decode(message.encoded()) == message)
        }
    }
}
