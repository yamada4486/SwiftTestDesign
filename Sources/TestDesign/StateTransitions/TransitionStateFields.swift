//
//  TransitionStateFields.swift
//  SwiftTestDesign
//

/// The state field declarations that determine a transition table's subject and state row types.
public protocol TransitionStateFieldContent {
    /// The table's labels for observable states, in verification order.
    associatedtype StateLabel: CaseIterable & Hashable

    /// The object or value observed by each field.
    associatedtype Subject

    /// A state label and the expected values for these fields, in order.
    associatedtype StateRow

    /// Binds the table's state rows to the observations used during verification.
    func observing(_ rows: [StateRow]) -> TransitionStateObservations<StateLabel, Subject>
}

/// The ordered key paths observed by every state row in a transition table.
public struct TransitionStateFields<StateLabel: CaseIterable & Hashable, Subject, First: Equatable, each Rest: Equatable>: TransitionStateFieldContent {
    private let first: KeyPath<Subject, First>
    private let rest: (repeat KeyPath<Subject, each Rest>)

    /// Observes one or more distinct key paths. Each value type fixes the corresponding state row entry type.
    public init(_ first: KeyPath<Subject, First>, _ rest: repeat KeyPath<Subject, each Rest>) {
        self.first = first
        self.rest = (repeat each rest)
    }

    /// Associates each state's expected values with the corresponding observations.
    public func observing(
        _ rows: [TransitionState<StateLabel, First, repeat each Rest>]
    ) -> TransitionStateObservations<StateLabel, Subject> {
        let cases = Array(StateLabel.allCases)
        var observations: [StateLabel: (Subject) -> [String]] = [:]
        for row in rows {
            observations[row.label] = { subject in
                row.differences(in: subject, keyPaths: first, repeat each rest)
            }
        }
        return TransitionStateObservations(stateLabels: cases, differencesByLabel: observations) {
            try validate(cases: cases, states: rows)
        }
    }

    private func validate(
        cases: [StateLabel],
        states: [TransitionState<StateLabel, First, repeat each Rest>]
    ) throws {
        var seen: Set<PartialKeyPath<Subject>> = [first]
        for keyPath in repeat each rest {
            guard seen.insert(keyPath).inserted else {
                throw TestDesignError("Observed field '\(keyPath)' is declared more than once.")
            }
        }

        guard !cases.isEmpty else { throw TestDesignError("At least one state is required.") }
        let domain = Set(cases)
        guard domain.count == cases.count else { throw TestDesignError("The state domain contains duplicate values.") }
        var defined = Set<StateLabel>()
        for state in states {
            guard domain.contains(state.label) else {
                throw TestDesignError("State '\(state.label)' is outside the state domain.")
            }
            guard defined.insert(state.label).inserted else {
                throw TestDesignError("State '\(state.label)' is defined more than once.")
            }
            try state.validate(keyPaths: first, repeat each rest)
        }
        for state in cases where !defined.contains(state) {
            throw TestDesignError("Missing definition for state '\(state)'.")
        }
        for (index, state) in states.enumerated() {
            for other in states.dropFirst(index + 1) where state.overlaps(other) {
                throw TestDesignError("States '\(state.label)' and '\(other.label)' overlap on the observed fields.")
            }
        }
    }
}

/// The checks produced by binding a transition table's state rows to its declared state fields.
/// The table uses them during validation and verification.
public struct TransitionStateObservations<StateLabel: Hashable, Subject> {
    let stateLabels: [StateLabel]
    fileprivate let differencesByLabel: [StateLabel: (Subject) -> [String]]
    let validate: () throws -> Void

    func check(_ subject: Subject, matches state: StateLabel, context: @autoclosure () -> String) throws {
        guard let differences = differencesByLabel[state] else {
            throw TestDesignError("Missing definition for state '\(state)'.")
        }
        let failures = differences(subject)
        if !failures.isEmpty {
            throw TestDesignError("\(context()): expected state '\(state)'. \(failures.joined(separator: "; ")).")
        }
    }
}
