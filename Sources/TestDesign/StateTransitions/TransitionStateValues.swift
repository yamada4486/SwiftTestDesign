//
//  TransitionStateValues.swift
//  SwiftTestDesign
//

/// The ordered key paths a transition table uses to read values for every state row.
///
/// The key paths determine the types and order of the entries in ``TransitionState``.
public struct TransitionStateValues<StateID: CaseIterable & Hashable, Subject, StateRow> {
    let observing: ([StateRow]) -> TransitionStateObservations<StateID, Subject>

    /// Observes one or more distinct key paths on the subject.
    public init<First: Equatable, each Rest: Equatable>(
        _ first: KeyPath<Subject, First>, _ rest: repeat KeyPath<Subject, each Rest>
    ) where StateRow == TransitionState<StateID, First, repeat each Rest> {
        let paths = StateKeyPaths<StateID, Subject, First, repeat each Rest>(first: first, rest: (repeat each rest))
        observing = paths.observing
    }
}

private struct StateKeyPaths<StateID: CaseIterable & Hashable, Subject, First: Equatable, each Rest: Equatable> {
    let first: KeyPath<Subject, First>
    let rest: (repeat KeyPath<Subject, each Rest>)

    func observing(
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
struct TransitionStateObservations<StateID: Hashable, Subject> {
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
