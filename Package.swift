// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CoverFlow",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CoverFlow", targets: ["CoverFlow"])
    ],
    targets: [
        .executableTarget(
            name: "CoverFlow",
            path: "Sources/CoverFlow",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("iTunesLibrary"),
                .linkedFramework("MediaPlayer")
            ]
        ),
        .testTarget(
            name: "CoverFlowTests",
            dependencies: ["CoverFlow"],
            path: "Tests/CoverFlowTests"
        )
    ]
)
