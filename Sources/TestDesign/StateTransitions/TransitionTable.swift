//
//  TransitionTable.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// The expected destination for one or more source states in an event column.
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

/// The state observations and event domain of a transition table.
public protocol TransitionTableDomain {
    /// The observable fields that supply the subject, state identifier, and state row types.
    associatedtype Fields: TransitionStateFieldContent

    /// The events that define the table's columns, in `allCases` order.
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

    /// Write `some EventColumns` to declare the expected transitions in the event columns.
    public typealias EventColumns = Collection<TransitionEvent<EventID, StateID>>
}

/// A finite specification of how an object's state changes in response to each event.
///
/// Declare the observations in `fields`, one ``TransitionState`` per state in `states`,
/// and a ``TransitionEvent`` for each explicit transition in `events`. Each validation
/// or verification reads these declarations once and captures both domains in `allCases` order.
/// An omitted state and event pair sends the event and expects the source state again.
/// Implement `initial()` to create a fresh subject and `perform(_:_:)` to send an event.
/// Call `await #verifyTransitions(table)` to verify every cell in order.
public protocol TransitionTable: TransitionTableDomain {
    /// The state rows inferred from the state declaration.
    associatedtype States: StateRows

    /// The event rules inferred from the event declaration.
    associatedtype Events: EventColumns

    /// The value returned by the event handler.
    associatedtype Actual

    /// The expected observations for each state identifier.
    @TransitionRowBuilder<Fields.StateRow> var states: States { get }

    /// The rules that specify the expected destination for a source state and event.
    @TransitionRowBuilder<TransitionEvent<EventID, StateID>> var events: Events { get }

    /// Creates a fresh subject in `initialState` for one cell.
    nonisolated(nonsending) func initial() async throws -> Subject

    /// Sends an event to the subject during preparation or when exercising the cell.
    nonisolated(nonsending) func perform(_ subject: inout Subject, _ event: EventID) async throws -> Actual

    /// Checks the cell's event result after its destination matches. The default accepts any result.
    nonisolated(nonsending) func expect(_ actual: Actual, _ source: StateID, _ event: EventID) async throws -> Bool
}

extension TransitionTable {
    /// Accepts the event result when the table only verifies destination states.
    public func expect(_ actual: Actual, _ source: StateID, _ event: EventID) -> Bool { true }

    /// Checks state definitions, event rules, and reachability from the initial state.
    public func validate() throws {
        _ = try TransitionMatrix(self).verificationPlan()
    }
}
