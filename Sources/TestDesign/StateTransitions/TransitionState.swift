//
//  TransitionState.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// One logical state and its expected observations in field declaration order.
///
/// A row can be shared by subjects whose fields have the same value types.
public struct TransitionState<StateID, each Value: Equatable> {
    let id: StateID
    private let matches: (repeat RuleMatch<each Value>)

    /// Defines a state using an exact expected value for every field.
    public init(_ id: StateID, _ values: repeat each Value) {
        self.init(id, matching: repeat .value(each values))
    }

    /// Defines a state using exact values and unconstrained fields.
    public init(_ id: StateID, matching matches: repeat RuleMatch<each Value>) {
        self.id = id
        self.matches = (repeat each matches)
    }

    func overlaps(_ other: Self) -> Bool {
        for (left, right) in repeat (each matches, each other.matches) {
            if !left.overlaps(right) { return false }
        }
        return true
    }

    func validate<Subject>(fields: repeat TransitionStateField<Subject, each Value>) throws {
        for (field, match) in repeat (each fields, each matches) {
            if case let .value(value) = match, value != value {
                throw TestDesignError("State '\(id)' expects a value for field '\(field.name)' that does not compare equal to itself.")
            }
        }
    }

    func differences<Subject>(in subject: Subject, fields: repeat TransitionStateField<Subject, each Value>) -> [String] {
        var differences: [String] = []
        for (field, match) in repeat (each fields, each matches) {
            if case let .value(expected) = match {
                let actual = field.read(subject)
                if expected != actual {
                    differences.append("\(field.name): expected \(String(describing: expected)), observed \(String(describing: actual))")
                }
            }
        }
        return differences
    }
}
