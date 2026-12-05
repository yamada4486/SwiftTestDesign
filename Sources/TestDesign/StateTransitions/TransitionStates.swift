//
//  TransitionStates.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// A named observation of a test subject, shared by every state in a transition table.
public struct TransitionField<Subject, Value: Equatable> {
    fileprivate let name: String
    fileprivate let read: (Subject) -> Value

    /// Reads a property at the given key path.
    public init(_ name: String, _ keyPath: KeyPath<Subject, Value>) {
        self.init(name, { $0[keyPath: keyPath] })
    }

    /// Reads an observed property or projection. The observation should be side-effect free.
    public init(_ name: String, _ read: @escaping (Subject) -> Value) {
        self.name = name
        self.read = read
    }
}

/// One logical state and its expected observations in field declaration order.
///
/// A row can be shared by subjects whose fields have the same value types.
public struct TransitionState<StateID, each Value: Equatable> {
    fileprivate let id: StateID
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

    fileprivate func overlaps(_ other: Self) -> Bool {
        for (left, right) in repeat (each matches, each other.matches) {
            if !left.overlaps(right) { return false }
        }
        return true
    }

    fileprivate func validate<Subject>(fields: repeat TransitionField<Subject, each Value>) throws {
        for (field, match) in repeat (each fields, each matches) {
            if case let .value(value) = match, value != value {
                throw TestDesignError("State '\(id)' expects a value for field '\(field.name)' that does not compare equal to itself.")
            }
        }
    }

    fileprivate func differences<Subject>(in subject: Subject, fields: repeat TransitionField<Subject, each Value>) -> [String] {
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

/// The observable definition of every named state of a test subject.
public struct TransitionStates<StateID: CaseIterable & Hashable, Subject> {
    let stateValues: [StateID]
    private let validateDefinition: () throws -> Void
    private let differencesByID: [StateID: (Subject) -> [String]]

    /// Defines the expected observations for every case of the state identifier type.
    ///
    /// The model captures the identifiers in `allCases` order. Each state takes one
    /// expected value or match per field, in the same order as the fields.
    public init<First, each Rest>(
        _ stateType: StateID.Type,
        observing first: TransitionField<Subject, First>,
        _ rest: repeat TransitionField<Subject, each Rest>,
        @TransitionRowBuilder<TransitionState<StateID, First, repeat each Rest>> states: () throws -> [TransitionState<StateID, First, repeat each Rest>]
    ) rethrows {
        let cases = Array(stateType.allCases)
        stateValues = cases
        let definitions = try states()
        var observations: [StateID: (Subject) -> [String]] = [:]
        for state in definitions {
            observations[state.id] = { subject in
                state.differences(in: subject, fields: first, repeat each rest)
            }
        }
        differencesByID = observations
        validateDefinition = {
            try Self.validate(cases: cases, states: definitions, fields: first, repeat each rest)
        }
    }

    private static func validate<each Value>(
        cases: [StateID],
        states: [TransitionState<StateID, repeat each Value>],
        fields: repeat TransitionField<Subject, each Value>
    ) throws {
        var names = Set<String>()
        for field in repeat each fields {
            guard field.name.contains(where: { !$0.isWhitespace }) else {
                throw TestDesignError("An observed field must have a name.")
            }
            guard names.insert(field.name).inserted else {
                throw TestDesignError("Observed field '\(field.name)' is declared more than once.")
            }
        }

        guard !cases.isEmpty else { throw TestDesignError("At least one state is required.") }
        let domain = Set(cases)
        guard domain.count == cases.count else { throw TestDesignError("The state domain contains duplicate values.") }
        var defined = Set<StateID>()
        for state in states {
            guard domain.contains(state.id) else {
                throw TestDesignError("State '\(state.id)' is outside the state domain.")
            }
            guard defined.insert(state.id).inserted else {
                throw TestDesignError("State '\(state.id)' is defined more than once.")
            }
            try state.validate(fields: repeat each fields)
        }
        for state in cases where !defined.contains(state) {
            throw TestDesignError("Missing definition for state '\(state)'.")
        }
        for (index, state) in states.enumerated() {
            for other in states.dropFirst(index + 1) where state.overlaps(other) {
                throw TestDesignError("States '\(state.id)' and '\(other.id)' overlap on the observed fields.")
            }
        }
    }

    /// Checks that every identifier has one distinct observation pattern.
    public func validate() throws {
        try validateDefinition()
    }

    func check(_ subject: Subject, matches state: StateID, context: @autoclosure () -> String) throws {
        guard let differences = differencesByID[state] else {
            throw TestDesignError("Missing definition for state '\(state)'.")
        }
        let failures = differences(subject)
        if !failures.isEmpty {
            throw TestDesignError("\(context()): expected state '\(state)'. \(failures.joined(separator: "; ")).")
        }
    }
}
