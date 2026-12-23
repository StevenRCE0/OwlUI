// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "OwlUI",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // One product per system. AirportUI (Metro) and PufferfishUI (Sailfish) go here too.
        .library(name: "WebbUI", targets: ["WebbUI"]),
    ],
    targets: [
        .target(name: "WebbUI"),
        .testTarget(name: "WebbUITests", dependencies: ["WebbUI"]),
    ]
)
