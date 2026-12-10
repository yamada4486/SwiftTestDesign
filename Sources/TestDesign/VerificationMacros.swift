//
//  VerificationMacros.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// Records a Swift Testing expectation for each feasible input combination in a ``RuleTable``.
///
/// Import `Testing` and call `await #verifyRules(table)` for both synchronous and
/// asynchronous implementations. An invalid table produces one failure at the call
/// site before `perform(_:)` runs. For a valid table, each failed comparison or
/// thrown error identifies the rule and inputs, and verification continues.
///
/// Use ``RuleTable/validate()`` to check the declarations on their own.
@freestanding(expression)
public macro verifyRules<Table: RuleTable>(_ table: Table) = #externalMacro(module: "TestDesignMacros", type: "VerifyRulesMacro")

/// Records a Swift Testing expectation for each state and event pair in a ``TransitionTable``.
///
/// Import `Testing` and call `await #verifyTransitions(table)` for both synchronous
/// and asynchronous implementations. An invalid table produces one failure at the
/// call site before `initialSubject` is read. For a valid table, each cell starts
/// with a fresh subject. A failure identifies the source and event, and verification
/// continues. The table's `expect(_:_:_:)` checks the event result after the
/// subject matches the expected destination.
///
/// Use ``TransitionTable/validate()`` to check the declarations on their own.
@freestanding(expression)
public macro verifyTransitions<Table: TransitionTable>(_ table: Table) = #externalMacro(module: "TestDesignMacros", type: "VerifyTransitionsMacro")
