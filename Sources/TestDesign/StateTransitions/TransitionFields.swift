//
//  TransitionFields.swift
//  SwiftTestDesign
//

/// The observations that determine the subject and state row types of a transition table.
public protocol TransitionFieldContent {
    /// The identifiers of the observable states, in verification order.
    associatedtype StateID: CaseIterable & Hashable

    /// The object or value observed by each field.
    associatedtype Subject

    /// A state identifier and the expected values for these fields, in order.
    associatedtype StateRow

    /// Binds the table's state rows to the observations used during verification.
    func observing(_ rows: [StateRow]) -> TransitionStates<StateID, Subject>
}

/// The ordered fields shared by the state rows of a transition table.
public struct TransitionFields<StateID: CaseIterable & Hashable, Subject, First: Equatable, each Rest: Equatable>: TransitionFieldContent {
    private let first: TransitionField<Subject, First>
    private let rest: (repeat TransitionField<Subject, each Rest>)

    /// Declares at least one field and fixes the expected value type at each row position.
    public init(
        _ stateType: StateID.Type,
        _ first: TransitionField<Subject, First>,
        _ rest: repeat TransitionField<Subject, each Rest>
    ) {
        self.first = first
        self.rest = (repeat each rest)
    }

    /// Associates each state's expected values with the corresponding observations.
    public func observing(_ rows: [TransitionState<StateID, First, repeat each Rest>]) -> TransitionStates<StateID, Subject> {
        TransitionStates(StateID.self, observing: first, repeat each rest) { rows }
    }
}
