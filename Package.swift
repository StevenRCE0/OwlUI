// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "OwlUI",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // One product per system. AirportUI (Metro) goes here too.
        .library(name: "WebbUI", targets: ["WebbUI"]),
        .library(name: "PufferfishUI", targets: ["PufferfishUI"]),
    ],
    targets: [
        // Shared by the products, and not one itself.
        .target(name: "OwlShapes"),
        .testTarget(name: "OwlShapesTests", dependencies: ["OwlShapes"]),
        .target(name: "WebbUI", dependencies: ["OwlShapes"]),
        .testTarget(name: "WebbUITests", dependencies: ["WebbUI"]),
        .target(name: "PufferfishUI", dependencies: ["OwlShapes"]),
        .testTarget(name: "PufferfishUITests", dependencies: ["PufferfishUI"]),
    ]
)
