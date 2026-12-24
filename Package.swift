// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription
import CompilerPluginSupport

let package = Package(
    name: "SlideKit",
    platforms: [.iOS(.v17), .macOS(.v14), .visionOS(.v1), .tvOS(.v17)],
    products: [
        .library(name: "SlideKit", targets: ["SlideKit"]),
        .library(name: "SlideKitPointerRemote", targets: ["SlideKitPointerRemote"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.0.0"),
        .package(url: "https://github.com/swiftlang/swift-syntax", from: "601.0.0"),
        .package(url: "https://github.com/mtj0928/SyntaxInk", from: "0.0.2"),
    ],
    targets: [
        .target(
            name: "SlideKit",
            dependencies: [
                "SlideKitMacros",
                "SlideKitPointerCore",
                .product(name: "SwiftSyntaxInk", package: "SyntaxInk"),
                .product(name: "SyntaxInk", package: "SyntaxInk")
            ]
        ),
        .macro(
            name: "SlideKitMacros",
            dependencies: [
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax")
            ]
        ),
        // Platform-independent pointer math and wire format, shared by the host and the remote.
        .target(name: "SlideKitPointerCore"),
        // The smartphone remote (iOS): Core Motion + Bonjour + WebSocket.
        .target(
            name: "SlideKitPointerRemote",
            dependencies: ["SlideKitPointerCore"]
        ),
        .testTarget(
            name: "SlideKitTests",
            dependencies: [
                "SlideKit",
                "SlideKitMacros",
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax")
            ]
        ),
        .testTarget(
            name: "SlideKitPointerCoreTests",
            dependencies: ["SlideKitPointerCore"]
        )
    ]
)
