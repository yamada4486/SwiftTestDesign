//
//  VerificationMacros.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// Checks a rule table and records a Swift Testing expectation for each case.
///
/// Import `Testing` in the test file. A failed case reports its input and
/// outcome at this macro invocation. An invalid table produces one failure before
/// the operation runs. A failed comparison or thrown operation error affects only its case.
/// Call `await #verifyRules(table)` for synchronous and asynchronous implementations.
@freestanding(expression)
public macro verifyRules<Table: RuleTable>(_ table: Table) = #externalMacro(module: "TestDesignMacros", type: "VerifyRulesMacro")

/// Verifies each supplied decision-table input against its expected outcome using equality.
@freestanding(expression)
public macro verifyRules<Input, Outcome: Equatable>(
    _ table: DecisionTable<Input, Outcome>, inputs: [Input],
    perform: nonisolated(nonsending) (Input) async throws -> Outcome
) = #externalMacro(module: "TestDesignMacros", type: "VerifyRulesMacro")

/// Verifies each supplied decision-table input with a custom comparison.
@freestanding(expression)
public macro verifyRules<Input, Actual, Outcome>(
    _ table: DecisionTable<Input, Outcome>, inputs: [Input],
    perform: nonisolated(nonsending) (Input) async throws -> Actual,
    expect: nonisolated(nonsending) (Actual, Outcome) async throws -> Bool
) = #externalMacro(module: "TestDesignMacros", type: "VerifyRulesMacro")

/// Checks a transition table and records a Swift Testing expectation for each cell.
///
/// Import `Testing` in the test file. Each failing cell identifies its source
/// and event at this macro invocation, including failures during preparation.
/// An invalid table produces one failure before any subject is created. After a
/// cell fails, verification continues with a fresh subject for the next cell.
/// Return a fresh subject from `initial`. After the cell reaches its destination,
/// `expect` checks the result from `perform` against the source state and event.
@freestanding(expression)
public macro verifyTransitions<Subject, StateID, EventID, Result>(
    _ table: TransitionTable<Subject, StateID, EventID>,
    initial: () throws -> Subject,
    perform: (_ subject: inout Subject, _ event: EventID) throws -> Result,
    expect: (_ result: Result, _ source: StateID, _ event: EventID) throws -> Bool = { _, _, _ in true }
) = #externalMacro(module: "TestDesignMacros", type: "VerifyTransitionsMacro")

/// Checks each state and event pair in order on the calling actor.
///
/// Use `await #verifyTransitions(table, initial:perform:expect:)` when the
/// subject factory, event handler, or result check is asynchronous. Each cell
/// starts with a fresh subject. The optional `expect` closure receives the
/// event result, source state, and event after the destination matches.
@freestanding(expression)
public macro verifyTransitions<Subject, StateID, EventID, Result>(
    _ table: TransitionTable<Subject, StateID, EventID>,
    initial: nonisolated(nonsending) () async throws -> Subject,
    perform: nonisolated(nonsending) (_ subject: inout Subject, _ event: EventID) async throws -> Result,
    expect: nonisolated(nonsending) (_ result: Result, _ source: StateID, _ event: EventID) async throws -> Bool = { _, _, _ in true }
) = #externalMacro(module: "TestDesignMacros", type: "VerifyTransitionsMacro")
