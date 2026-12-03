//
//  TestDesignError.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A validation failure in a decision table.
public struct TestDesignError: Error, Equatable, CustomStringConvertible {
    /// The diagnostic message describing the validation failure.
    public let description: String

    /// Creates a validation error with the given diagnostic message.
    ///
    /// - Parameter description: A description of the failure, including the
    ///   affected input or rule when applicable.
    package init(_ description: String) {
        self.description = description
    }
}
