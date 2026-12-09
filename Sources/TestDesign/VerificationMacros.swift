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

/// Checks a transition table and records a Swift Testing expectation for each cell.
///
/// Import `Testing` in the test file. Each failing cell identifies its source
/// and event at this macro invocation, including failures during preparation.
/// An invalid table produces one failure before any subject is created. After a
/// cell fails, verification continues with a fresh subject for the next cell.
/// After the cell reaches its destination, the table's `expect(_:_:_:)` checks
/// the result from `perform(_:_:)` against the source state and event.
/// Call `await #verifyTransitions(table)` for synchronous and asynchronous implementations.
@freestanding(expression)
public macro verifyTransitions<Table: TransitionTable>(_ table: Table) = #externalMacro(module: "TestDesignMacros", type: "VerifyTransitionsMacro")
