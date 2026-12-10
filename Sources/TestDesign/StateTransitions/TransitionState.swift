//
//  TransitionState.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// A table-defined label and the field observations that describe its logical state.
///
/// A row can be shared by subjects whose fields have the same value types.
/// It is `Sendable` when its label and field values are `Sendable`.
public struct TransitionState<StateLabel, each Value: Equatable> {
    let label: StateLabel
    private let matches: (repeat RuleMatch<each Value>)

    /// Associates the label with exact values in field declaration order.
    public init(label: StateLabel, _ values: repeat each Value) {
        self.init(label: label, matching: repeat .value(each values))
    }

    /// Associates the label with exact values and unconstrained fields in declaration order.
    public init(label: StateLabel, matching matches: repeat RuleMatch<each Value>) {
        self.label = label
        self.matches = (repeat each matches)
    }

    func overlaps(_ other: Self) -> Bool {
        for (left, right) in repeat (each matches, each other.matches) {
            if !left.overlaps(right) { return false }
        }
        return true
    }

    func validate<Subject>(keyPaths: repeat KeyPath<Subject, each Value>) throws {
        for (keyPath, match) in repeat (each keyPaths, each matches) {
            if case let .value(value) = match, value != value {
                throw TestDesignError("State '\(label)' expects a value for field '\(keyPath)' that does not compare equal to itself.")
            }
        }
    }

    func differences<Subject>(in subject: Subject, keyPaths: repeat KeyPath<Subject, each Value>) -> [String] {
        var differences: [String] = []
        for (keyPath, match) in repeat (each keyPaths, each matches) {
            if case let .value(expected) = match {
                let actual = subject[keyPath: keyPath]
                if expected != actual {
                    differences.append("\(keyPath): expected \(String(describing: expected)), observed \(String(describing: actual))")
                }
            }
        }
        return differences
    }
}

extension TransitionState: Sendable where StateLabel: Sendable, repeat each Value: Sendable {}
