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
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "TestDesign", targets: ["TestDesign"])],
    targets: [
        .target(name: "TestDesign"),
        .testTarget(name: "TestDesignTests", dependencies: ["TestDesign"])
    ]
)
