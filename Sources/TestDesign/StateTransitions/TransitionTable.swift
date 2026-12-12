//
//  TransitionTable.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// The expected destination for one or more source states in an event column.
///
/// The declaration is `Sendable` when its event and state identifiers are `Sendable`.
public struct TransitionEvent<EventID, StateID: Equatable> {
    let source: RuleMatch<StateID>
    let id: EventID
    let destination: StateID

    /// Declares the destination when the source state receives the event identified by `id`.
    public init(id: EventID, from source: StateID, to destination: StateID) {
        self.init(id: id, from: .value(source), to: destination)
    }

    /// Pass `.any` as the source to apply this event rule to every declared state.
    ///
    /// If the state identifier type also has an `any` case, use `RuleMatch.any` for
    /// the wildcard or qualify the enum case to select only that state.
    /// Two explicit rules that match the same source and event cause validation to fail.
    public init(id: EventID, from source: RuleMatch<StateID>, to destination: StateID) {
        self.source = source
        self.id = id
        self.destination = destination
    }
}

extension TransitionEvent: Sendable where EventID: Sendable, StateID: Sendable {}

/// The subject, states, and events that define a transition table.
public protocol TransitionTableDomain {
    /// The object or value under test, inferred from `initialSubject`.
    associatedtype Subject

    /// The state identifier inferred from `initialStateID`. Its `allCases` order determines the row order during verification.
    associatedtype StateID: CaseIterable & Hashable

    /// The events that define the table's columns, in `allCases` order.
    associatedtype EventID: CaseIterable & Hashable

    /// The identifier of the state row that each fresh subject must match.
    var initialStateID: StateID { get }

    /// A fresh subject that matches the state row identified by `initialStateID`. Verification reads this property once per cell.
    /// For a class, return a new instance from the getter each time.
    nonisolated(nonsending) var initialSubject: Subject { get async throws }
}

extension TransitionTableDomain {
    /// Write `EventColumns` to declare the expected transitions in the event columns.
    public typealias EventColumns = [TransitionEvent<EventID, StateID>]

    /// Declares the key paths that supply the values for each state row, for example `StateValues(\.isEditing, \.selection)`.
    public typealias StateValues<First: Equatable, each Rest: Equatable> =
        TransitionStateValues<StateID, Subject, TransitionState<StateID, First, repeat each Rest>>
}

/// A finite specification of how a subject's state changes in response to each event.
///
/// Declare the observed key paths in `values`, one ``TransitionState`` per state identifier in `states`,
/// and a ``TransitionEvent`` for each explicit transition in `events`. Each validation
/// or verification reads these declarations once and captures both domains in `allCases` order.
/// An omitted state and event pair sends the event and expects the source state again.
/// Provide a fresh `initialSubject` for each cell and implement `perform(_:_:)` to send an event.
/// Call `await #verifyTransitions(table)` to verify every cell in order.
public protocol TransitionTable: TransitionTableDomain {
    /// The state row inferred from the key paths in `values`.
    associatedtype StateRow

    /// The value returned by the event handler.
    associatedtype Actual

    /// The key paths used to read the subject's values, in the order each state row expects.
    var values: TransitionStateValues<StateID, Subject, StateRow> { get }

    /// One row of expected field values for each identifier in `StateID.allCases`.
    @TransitionRowBuilder<StateRow> var states: StateRows { get }

    /// The rules that specify the expected destination for a source state and event.
    @TransitionRowBuilder<TransitionEvent<EventID, StateID>> var events: EventColumns { get }

    /// Sends an event to the subject during preparation or when exercising the cell.
    ///
    /// Verification checks the subject's state after each event. Only the final event's
    /// return value is passed to `expect(_:_:_:)`. Implement this method synchronously or asynchronously.
    nonisolated(nonsending) func perform(_ subject: inout Subject, _ event: EventID) async throws -> Actual

    /// Checks the final event's return value using the cell's source state ID and event ID.
    ///
    /// Verification calls this method after the subject matches the expected destination.
    /// Return `false` or throw to report a failure for this cell. The default accepts any result.
    nonisolated(nonsending) func expect(_ actual: Actual, _ source: StateID, _ event: EventID) async throws -> Bool
}

extension TransitionTable {
    /// Write `StateRows` for the result of the table's state declaration.
    public typealias StateRows = [StateRow]

    /// Accepts the event result when the table only verifies destination states.
    public func expect(_ actual: Actual, _ source: StateID, _ event: EventID) -> Bool { true }

    /// Checks state definitions, event rules, and reachability from the initial state.
    ///
    /// Throws a ``TestDesignError`` for an invalid declaration. Validation completes
    /// before verification reads `initialSubject` or calls `perform` or `expect`.
    public func validate() throws {
        _ = try TransitionMatrix(self).verificationPlan()
    }
}
