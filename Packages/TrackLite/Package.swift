// swift-tools-version: 6.0
//
//  Package.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import PackageDescription

let package = Package(
    name: "TrackLite",
    platforms: [
        .iOS(.v17),
        // macOS is supported so the SDK stays portable and so `swift test`
        // can run the suite from the command line without a simulator.
        .macOS(.v14)
    ],
    products: [
        // The public SDK product that host apps depend on.
        .library(
            name: "TrackLite",
            targets: ["TrackLite"]
        )
    ],
    targets: [
        .target(
            name: "TrackLite"
        ),
        .testTarget(
            name: "TrackLiteTests",
            dependencies: ["TrackLite"]
        )
    ]
)

// The whole package builds in Swift 6 language mode with strict concurrency,
// mirroring how a modern analytics SDK would ship to consumers.
for target in package.targets {
    target.swiftSettings = [
        .swiftLanguageMode(.v6)
    ]
}
