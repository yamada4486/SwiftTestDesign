//
//  TransitionStateValues.swift
//  SwiftTestDesign
//

/// A declaration of the values a transition table observes on its subject.
public protocol TransitionStateValueContent {
    /// The identifiers for observable states, in verification order.
    associatedtype StateID: CaseIterable & Hashable

    /// The subject from which the table reads the observed values.
    associatedtype Subject

    /// A state identifier and the expected values in declaration order.
    associatedtype StateRow

    /// Binds the table's state rows to the observations used during verification.
    func observing(_ rows: [StateRow]) -> TransitionStateObservations<StateID, Subject>
}

/// The ordered key paths a transition table uses to read values for every state row.
public struct TransitionStateValues<StateID: CaseIterable & Hashable, Subject, First: Equatable, each Rest: Equatable>: TransitionStateValueContent {
    private let first: KeyPath<Subject, First>
    private let rest: (repeat KeyPath<Subject, each Rest>)

    /// Observes one or more distinct key paths. Each value type fixes the corresponding state row entry type.
    public init(_ first: KeyPath<Subject, First>, _ rest: repeat KeyPath<Subject, each Rest>) {
        self.first = first
        self.rest = (repeat each rest)
    }

    /// Associates each state's expected values with the corresponding observations.
    public func observing(
        _ rows: [TransitionState<StateID, First, repeat each Rest>]
    ) -> TransitionStateObservations<StateID, Subject> {
        let cases = Array(StateID.allCases)
        var observations: [StateID: (Subject) -> [String]] = [:]
        // Capturing the variadic row directly can crash optimized Swift 6.4 builds.
        for index in rows.indices {
            observations[rows[index].id] = { subject in
                rows[index].differences(in: subject, keyPaths: first, repeat each rest)
            }
        }
        return TransitionStateObservations(stateIDs: cases, differencesByID: observations) { domain in
            try validate(states: rows, ids: cases, domain: domain)
        }
    }

    private func validate(
        states: [TransitionState<StateID, First, repeat each Rest>],
        ids: [StateID],
        domain: Set<StateID>
    ) throws {
        var seen: Set<PartialKeyPath<Subject>> = [first]
        for keyPath in repeat each rest {
            guard seen.insert(keyPath).inserted else {
                throw TestDesignError("Observed field '\(keyPath)' is declared more than once.")
            }
        }

        var defined = Set<StateID>()
        for state in states {
            guard domain.contains(state.id) else {
                throw TestDesignError("State '\(state.id)' is outside the state domain.")
            }
            guard defined.insert(state.id).inserted else {
                throw TestDesignError("State '\(state.id)' is defined more than once.")
            }
            try state.validate(keyPaths: first, repeat each rest)
        }
        for state in ids where !defined.contains(state) {
            throw TestDesignError("Missing definition for state '\(state)'.")
        }
        for (index, state) in states.enumerated() {
            for other in states.dropFirst(index + 1) where state.overlaps(other) {
                throw TestDesignError("States '\(state.id)' and '\(other.id)' overlap on the observed fields.")
            }
        }
    }
}

/// The checks produced by binding a transition table's state rows to its observed values.
/// The table uses them during validation and verification.
public struct TransitionStateObservations<StateID: Hashable, Subject> {
    let stateIDs: [StateID]
    fileprivate let differencesByID: [StateID: (Subject) -> [String]]
    let validate: (Set<StateID>) throws -> Void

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
