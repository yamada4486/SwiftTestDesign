//
//  TransitionTable.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// An edge in a transition table, labeled with the event that triggers it.
public struct TransitionEvent<EventID, StateID: Equatable> {
    let source: RuleMatch<StateID>
    let event: EventID
    let destination: StateID

    /// Declares what happens when the source state receives this event.
    public init(_ event: EventID, from source: StateID, to destination: StateID) {
        self.init(event, from: .value(source), to: destination)
    }

    /// Pass `.any` as the source to apply this event rule to every declared state.
    ///
    /// If the state identifier also has an `any` case, use `RuleMatch.any` for
    /// the wildcard or qualify the enum case to select only that state.
    /// Two explicit rules that match the same source and event cause validation to fail.
    public init(_ event: EventID, from source: RuleMatch<StateID>, to destination: StateID) {
        self.source = source
        self.event = event
        self.destination = destination
    }
}

/// The state observations and event domain shared by a transition table's row declarations.
public protocol TransitionTableDomain {
    /// The observable fields that supply the subject, state identifier, and state row types.
    associatedtype Fields: TransitionFieldContent

    /// The events to send to each state, in `allCases` order.
    associatedtype EventID: CaseIterable & Hashable

    /// The named observations shared by every state.
    var fields: Fields { get }

    /// The state expected of each fresh subject.
    var initialState: Fields.StateID { get }
}

extension TransitionTableDomain {
    /// The type observed by this table's fields.
    public typealias Subject = Fields.Subject

    /// The identifier supplied by the field declaration.
    public typealias StateID = Fields.StateID

    /// Write `some StateRows` for the result of the table's state declaration.
    public typealias StateRows = Collection<Fields.StateRow>

    /// Write `some EventRows` for the result of the table's event declaration.
    public typealias EventRows = Collection<TransitionEvent<EventID, StateID>>
}

/// A finite specification of how an object's state changes in response to each event.
///
/// Declare the observations in `fields`, one ``TransitionState`` per state in `states`,
/// and a ``TransitionEvent`` for each explicit transition in `events`. Each validation
/// or verification reads these declarations once and captures both domains in `allCases` order.
/// An omitted state and event pair sends the event and expects the source state again.
/// Pass the table, a fresh subject factory, and the event handler to
/// `#verifyTransitions(table, initial:perform:)`.
public protocol TransitionTable: TransitionTableDomain {
    /// The state rows inferred from the state declaration.
    associatedtype States: StateRows

    /// The event rules inferred from the event declaration.
    associatedtype Events: EventRows

    /// The expected observations for each state identifier.
    @TransitionRowBuilder<Fields.StateRow> var states: States { get }

    /// The explicit transitions between states.
    @TransitionRowBuilder<TransitionEvent<EventID, StateID>> var events: Events { get }
}

extension TransitionTable {
    /// Checks state definitions, event rules, and reachability from the initial state.
    public func validate() throws {
        _ = try TransitionMatrix(self).verificationPlan()
    }
}
