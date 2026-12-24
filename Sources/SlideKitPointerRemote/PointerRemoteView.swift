//
//  PointerRemoteView.swift
//

#if os(iOS)
import SwiftUI
import UIKit

/// A ready-made remote screen: pick a presentation, then hold the big button to show the laser.
///
/// The pointer moves by how much you turn the phone from where it is now, so there is no
/// calibration. If it drifts to an edge, tap "Center" or just turn back.
public struct PointerRemoteView: View {
    @StateObject private var client = PointerRemoteClient()

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                switch client.state {
                case .connected(let name):
                    RemoteControls(client: client)
                        .navigationTitle(name)
                        .toolbar {
                            Button("Disconnect") { client.disconnect() }
                        }
                default:
                    HostList(client: client)
                        .navigationTitle("Presentations")
                }
            }
        }
        .onAppear {
            client.startBrowsing()
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}

private struct HostList: View {
    @ObservedObject var client: PointerRemoteClient

    var body: some View {
        List {
            if case .connecting(let name) = client.state {
                Label("Connecting to \(name)…", systemImage: "antenna.radiowaves.left.and.right")
            }
            if case .failed(let message) = client.state {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            Section {
                ForEach(client.hosts) { host in
                    Button {
                        client.connect(to: host)
                    } label: {
                        Label(host.name, systemImage: "play.rectangle")
                    }
                }
            } footer: {
                Text(client.hosts.isEmpty
                     ? "Open a SlideKit presentation on a Mac on the same Wi-Fi."
                     : "Tap a presentation to use this phone as its laser pointer.")
            }
        }
    }
}

private struct RemoteControls: View {
    @ObservedObject var client: PointerRemoteClient
    @State private var isPressing = false

    var body: some View {
        VStack(spacing: 24) {
            if let status = client.slideStatus {
                Text("\(status.index + 1) / \(status.count)")
                    .font(.title2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            laserButton

            HStack(spacing: 16) {
                Button { client.back() } label: {
                    Label("Back", systemImage: "chevron.left")
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                Button { client.recenter() } label: {
                    Label("Center", systemImage: "scope")
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                Button { client.forward() } label: {
                    Label("Next", systemImage: "chevron.right")
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
            }
            .buttonStyle(.bordered)

            VStack(alignment: .leading) {
                Text("Speed \(client.sensitivity, format: .number.precision(.fractionLength(1)))x")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Slider(value: $client.sensitivity, in: 0.3...3.0)
                    .accessibilityLabel("Pointer speed")
            }

            if !client.isGyroAvailable {
                Text("This device has no gyroscope.")
                    .foregroundStyle(.red)
            }
        }
        .padding()
    }

    private var laserButton: some View {
        Circle()
            .fill(isPressing ? Color.red : Color.red.opacity(0.25))
            .overlay {
                VStack {
                    Image(systemName: "light.beacon.max")
                        .font(.system(size: 44))
                    Text(isPressing ? "Pointing" : "Hold to point")
                        .font(.headline)
                }
                .foregroundStyle(isPressing ? .white : .red)
            }
            .frame(maxWidth: 280, maxHeight: 280)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !isPressing else { return }
                        isPressing = true
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        client.setLaser(true)
                    }
                    .onEnded { _ in
                        isPressing = false
                        client.setLaser(false)
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("Laser pointer")
            .accessibilityHint("Hold and turn the phone to move the pointer.")
            .accessibilityAddTraits(.isButton)
    }
}
#endif
