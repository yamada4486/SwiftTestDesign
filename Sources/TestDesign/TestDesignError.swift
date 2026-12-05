//
//  TestDesignError.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A failure describing an invalid test table or an unexpected state observation.
public struct TestDesignError: Error, Equatable, CustomStringConvertible {
    /// The diagnostic identifying the affected declaration or observation.
    public let description: String

    package init(_ description: String) {
        self.description = description
    }
}
