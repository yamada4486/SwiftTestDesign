//
//  TransitionState.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// A state identifier and the field observations that describe that state.
///
/// A row can be shared by subjects whose fields have the same value types.
/// It is `Sendable` when its identifier and field values are `Sendable`.
public struct TransitionState<StateID, each Value: Equatable> {
    let id: StateID
    private let matches: (repeat RuleMatch<each Value>)

    /// Defines a state with an exact value for each key path in the table's `fields`, in declaration order.
    public init(id: StateID, fields values: repeat each Value) {
        self.init(id: id, fieldsMatching: repeat .value(each values))
    }

    /// Defines a state with one ``RuleMatch`` per key path in the table's `fields`, in declaration order.
    public init(id: StateID, fieldsMatching matches: repeat RuleMatch<each Value>) {
        self.id = id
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
                throw TestDesignError("State '\(id)' expects a value for field '\(keyPath)' that does not compare equal to itself.")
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

extension TransitionState: Sendable where StateID: Sendable, repeat each Value: Sendable {}
