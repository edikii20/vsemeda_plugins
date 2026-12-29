// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "debug_panel",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "debug-panel", targets: ["debug_panel"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "debug_panel",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
