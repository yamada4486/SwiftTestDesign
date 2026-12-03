// swift-tools-version: 6.4

//
//  Package.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import PackageDescription

let package = Package(
    name: "TestDesign",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .macCatalyst(.v26),
        .watchOS(.v26),
        .tvOS(.v26),
        .visionOS(.v26)
    ],
    products: [.library(name: "TestDesign", targets: ["TestDesign"])],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.1.0")
    ],
    targets: [
        .target(name: "TestDesign"),
        .testTarget(name: "TestDesignTests", dependencies: ["TestDesign"])
    ]
)
