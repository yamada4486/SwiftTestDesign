//
//  TransitionStateFields.swift
//  SwiftTestDesign
//

/// A named observation of a test subject, shared by every state in a transition table.
public struct TransitionStateField<Subject, Value: Equatable> {
    let name: String
    let read: (Subject) -> Value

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

/// The state field declarations that determine a transition table's subject and state row types.
public protocol TransitionStateFieldContent {
    /// The identifiers of the observable states, in verification order.
    associatedtype StateID: CaseIterable & Hashable

    /// The object or value observed by each field.
    associatedtype Subject

    /// A state identifier and the expected values for these fields, in order.
    associatedtype StateRow

    /// Binds the table's state rows to the observations used during verification.
    func observing(_ rows: [StateRow]) -> TransitionStateObservations<StateID, Subject>
}

/// The ordered fields shared by the state rows of a transition table.
public struct TransitionStateFields<StateID: CaseIterable & Hashable, Subject, First: Equatable, each Rest: Equatable>: TransitionStateFieldContent {
    private let first: TransitionStateField<Subject, First>
    private let rest: (repeat TransitionStateField<Subject, each Rest>)

    /// Declares at least one field and fixes the expected value type at each row position.
    public init(
        _ stateType: StateID.Type,
        _ first: TransitionStateField<Subject, First>,
        _ rest: repeat TransitionStateField<Subject, each Rest>
    ) {
        self.first = first
        self.rest = (repeat each rest)
    }

    /// Associates each state's expected values with the corresponding observations.
    public func observing(
        _ rows: [TransitionState<StateID, First, repeat each Rest>]
    ) -> TransitionStateObservations<StateID, Subject> {
        let cases = Array(StateID.allCases)
        var observations: [StateID: (Subject) -> [String]] = [:]
        for row in rows {
            observations[row.id] = { subject in
                row.differences(in: subject, fields: first, repeat each rest)
            }
        }
        return TransitionStateObservations(stateValues: cases, differencesByID: observations) {
            try validate(cases: cases, states: rows, fields: first, repeat each rest)
        }
    }

    private func validate<each Value>(
        cases: [StateID],
        states: [TransitionState<StateID, repeat each Value>],
        fields: repeat TransitionStateField<Subject, each Value>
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
}

/// The checks produced by binding a transition table's state rows to its declared state fields.
/// The table uses them during validation and verification.
public struct TransitionStateObservations<StateID: Hashable, Subject> {
    let stateValues: [StateID]
    fileprivate let differencesByID: [StateID: (Subject) -> [String]]
    let validate: () throws -> Void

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
