//
//  SlidePointerOverlay.swift
//

#if canImport(Network)
import SwiftUI

/// How the laser pointer looks. Sizes are in slide points (a 1920 x 1080 slide by default).
public struct SlidePointerStyle: Sendable {
    public var color: Color
    public var diameter: CGFloat
    public var glowRadius: CGFloat

    public init(color: Color = .red, diameter: CGFloat = 28, glowRadius: CGFloat = 18) {
        self.color = color
        self.diameter = diameter
        self.glowRadius = glowRadius
    }

    public static let laser = SlidePointerStyle()
}

private struct SlidePointerModifier: ViewModifier {
    @ObservedObject var host: SlidePointerHost
    let style: SlidePointerStyle

    @Environment(\.isExportingPDF) private var isExportingPDF

    func body(content: Content) -> some View {
        content.overlay {
            if !isExportingPDF {
                GeometryReader { proxy in
                    Circle()
                        .fill(style.color)
                        .overlay(Circle().fill(.white.opacity(0.6)).padding(style.diameter * 0.3))
                        .frame(width: style.diameter, height: style.diameter)
                        .shadow(color: style.color.opacity(0.9), radius: style.glowRadius)
                        .position(
                            x: host.position.x * proxy.size.width,
                            y: host.position.y * proxy.size.height
                        )
                        .opacity(host.isLaserOn ? 1 : 0)
                        .animation(.easeOut(duration: 0.12), value: host.isLaserOn)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// Draws the laser pointer that a smartphone remote moves.
    ///
    /// Apply it to the slide content (the view you pass to `PresentationView`), so the pointer
    /// shows on both the presentation and presenter windows and never in exported PDFs.
    public func slidePointer(_ host: SlidePointerHost, style: SlidePointerStyle = .laser) -> some View {
        modifier(SlidePointerModifier(host: host, style: style))
    }
}
#endif
