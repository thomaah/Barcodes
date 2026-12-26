// swift-tools-version: 6.0
// Created by thomaah under the Apache License, Version 2.0.
import PackageDescription

let package = Package(
    name: "EANKit",
    // macOS is listed so the tests run with `swift test`, without a simulator.
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "EANKit", targets: ["EANKit"]),
    ],
    targets: [
        .target(name: "EANCore"),
        .target(name: "EANRendering", dependencies: ["EANCore"]),
        .target(name: "EANStore", dependencies: ["EANCore"]),
        .target(name: "EANKit", dependencies: ["EANCore", "EANRendering", "EANStore"]),
        .testTarget(name: "EANCoreTests", dependencies: ["EANCore"]),
        .testTarget(name: "EANRenderingTests", dependencies: ["EANRendering"]),
        .testTarget(name: "EANStoreTests", dependencies: ["EANStore"]),
    ]
)
