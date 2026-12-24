# Smartphone laser pointer

Use an iPhone as a laser pointer for a SlideKit presentation, inspired by
[smartphointer](https://gttk7940.github.io/smartphointer/).

- **No calibration.** You never point at the corners of the screen. The pointer moves by how much
  you turn the phone from where it is now (air-mouse style), so it works from any seat and any angle.
- **Hold to point.** The laser shows only while you hold the big button, like a real laser pointer.
  Gyro drift cannot build up while the button is released. If the pointer reaches an edge, turn back
  or tap **Center**.
- **Any grip.** Gravity decides what "horizontal" and "vertical" mean, so you can hold the phone flat
  like a TV remote (top edge toward the screen) or upright like a camera (back toward the screen),
  and rolling it in your hand does not move the laser.
- **Next / Back** buttons drive `SlideIndexController`, and the phone shows "3 / 12".
- **Low latency.** Core Motion at 100 Hz, a 1€ filter against hand tremor, WebSocket frames over TCP
  with Nagle turned off, found with Bonjour on the same Wi-Fi (peer-to-peer Wi-Fi is allowed too).

## Pieces

| Target | Platform | What it does |
| --- | --- | --- |
| `SlideKitPointerCore` | any | `AirMouse` (gyro + gravity → yaw/pitch deltas), `OneEuroFilter`, `PointerIntegrator`, `PointerMessage` (JSON wire format). Unit tested. |
| `SlideKit` (`Sources/SlideKit/Pointer`) | macOS, iOS, tvOS, visionOS | `SlidePointerHost` advertises `_slidekitptr._tcp` and receives movements. `.slidePointer(host)` draws the laser. |
| `SlideKitPointerRemote` (product) | iOS | `PointerRemoteClient` (Bonjour browser, Core Motion, WebSocket) and a ready-made `PointerRemoteView`. |
| `PointerRemote/` | iOS app | A three-line app around `PointerRemoteView`, generated with XcodeGen. |

## Use it in your slides (Mac)

```swift
import SlideKit

@main
struct MySlidesApp: App {
    private static let configuration = SlideConfiguration()
    private static let pointerHost = SlidePointerHost(
        slideIndexController: configuration.slideIndexController,
        slideSize: configuration.size
    )

    var presentationContentView: some View {
        SlideRouterView(slideIndexController: Self.configuration.slideIndexController)
            .slidePointer(Self.pointerHost)   // draws the laser, hidden in PDF export
    }

    var body: some Scene {
        WindowGroup {
            PresentationView(slideSize: Self.configuration.size) { presentationContentView }
                .onAppear { Self.pointerHost.start() }
        }
        // ...
    }
}
```

The Mac app also needs:

- Entitlement `com.apple.security.network.server` (App Sandbox).
- Info.plist `NSLocalNetworkUsageDescription`, and `NSBonjourServices` with `_slidekitptr._tcp`.

`SlideKitDemo-macOS` in this repository already has all of this.

## Build and try it

The folder must be named `SlideKit`, because the demo projects reference the package as `../../SlideKit`.

1. Mac: open `SlideKit.xcworkspace`, pick the `SlideKitDemo-macOS` scheme, and run. Allow local network
   access if macOS asks.
2. iPhone (a real device; the simulator has no gyroscope):
   ```sh
   brew install xcodegen      # once
   cd PointerRemote
   xcodegen
   open PointerRemote.xcodeproj
   ```
   Pick your Team under Signing & Capabilities (a free personal team works), change the bundle id if
   needed, and run on the iPhone. Allow local network access.
3. Put both on the same Wi-Fi, tap the Mac's name in the list, hold the red button and turn the phone.

Without XcodeGen: in Xcode create a new iOS App, add the local package (this folder), link
`SlideKitPointerRemote`, show `PointerRemoteView()` in the `WindowGroup`, and add the two Info.plist
keys above.

## Tuning

- Speed: the slider on the phone (0.3x to 3x), or `SlidePointerHost(gain:)` (slide widths per radian;
  the default 2.0 sweeps the full width in about 29 degrees).
- Steadiness: `OneEuroFilter(minCutoff:beta:)` in `PointerRemoteClient`. Lower `minCutoff` is steadier,
  higher `beta` follows quick sweeps with less lag.
- Look: `.slidePointer(host, style: SlidePointerStyle(color: .green, diameter: 36, glowRadius: 24))`.

## Wire format

One WebSocket text frame per message, holding the JSON form of `PointerMessage`, for example
`{"move":{"dx":0.0031,"dy":-0.0012}}`. `dx` and `dy` are radians of phone rotation; the host turns
them into slide coordinates. Because it is plain WebSocket, another client (a web page, an Apple
Watch, a game controller) can drive the same host.
