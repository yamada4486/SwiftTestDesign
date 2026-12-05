// swift-tools-version: 6.4

//
//  Package.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import CompilerPluginSupport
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
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.1.0"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "604.0.0")
    ],
    targets: [
        .macro(
            name: "TestDesignMacros",
            dependencies: [
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax")
            ]
        ),
        .target(name: "TestDesign", dependencies: ["TestDesignMacros"]),
        .testTarget(name: "TestDesignTests", dependencies: ["TestDesign"])
    ]
)
