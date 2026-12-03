//
//  VerifyRules.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// Passes each feasible combination's representative inputs and expected outcome directly to `expect`.
///
/// A single column supplies its input directly. Multiple columns supply a tuple in column order.
/// The entire table is validated before the first assertion.
public func verifyRules<each Value, each Input, Outcome: Sendable>(
    _ columns: repeat Column<each Value, each Input>,
    @DecisionRuleBuilder<Outcome, repeat each Value> rules: () -> [Rule<Outcome, repeat each Value>],
    expect: (_ inputs: (repeat each Input), _ expected: Outcome) throws -> Void
) throws {
    for (inputs, expected) in try verificationRows(repeat each columns, rules: rules()) {
        try expect((repeat each inputs), expected)
    }
}

/// Verifies each feasible combination in column order after validating the entire table.
///
/// For each combination, passes the representative inputs to `perform` and its
/// result and the matching rule's outcome to `expect`. A thrown error stops verification.
public func verifyRules<each Value, each Input, Outcome: Sendable>(
    _ columns: repeat Column<each Value, each Input>,
    @DecisionRuleBuilder<Outcome, repeat each Value> rules: () -> [Rule<Outcome, repeat each Value>],
    perform: (repeat each Input) throws -> Outcome,
    expect: (_ actual: Outcome, _ expected: Outcome) throws -> Void
) throws {
    for (inputs, expected) in try verificationRows(repeat each columns, rules: rules()) {
        try expect(perform(repeat each inputs), expected)
    }
}

/// Awaits each operation and its assertions before starting the next feasible combination.
///
/// The table is validated before the first operation. Errors from the table,
/// the operation, or its assertions propagate to the caller.
public func verifyRules<each Value, each Input, Outcome: Sendable>(
    _ columns: repeat Column<each Value, each Input>,
    isolation: isolated (any Actor)? = #isolation,
    @DecisionRuleBuilder<Outcome, repeat each Value> rules: () -> [Rule<Outcome, repeat each Value>],
    perform: @isolated(any) (repeat each Input) async throws -> Outcome,
    expect: @isolated(any) (_ actual: Outcome, _ expected: Outcome) async throws -> Void
) async throws {
    for (inputs, expected) in try verificationRows(repeat each columns, rules: rules()) {
        try await expect(perform(repeat each inputs), expected)
    }
}

/// Passes each supplied input and its expected outcome directly to `expect`, in input order.
///
/// Before the first assertion, verification checks that every input is unique,
/// that each one matches a feasible rule, and that every rule with a reachable
/// outcome has at least one input.
public func verifyRules<Input, Outcome>(
    _ table: DecisionTable<Input, Outcome>,
    inputs: [Input],
    expect: (_ input: Input, _ expected: Outcome) throws -> Void
) throws {
    for (input, expected) in try table.rows(for: inputs) {
        try expect(input, expected)
    }
}

/// Classifies the supplied inputs and verifies each operation in their given order.
///
/// The entire table and coverage of its rules are checked before the first operation.
public func verifyRules<Input, Outcome>(
    _ table: DecisionTable<Input, Outcome>,
    inputs: [Input],
    perform: (_ input: Input) throws -> Outcome,
    expect: (_ actual: Outcome, _ expected: Outcome) throws -> Void
) throws {
    for (input, expected) in try table.rows(for: inputs) {
        try expect(perform(input), expected)
    }
}

/// Classifies the supplied inputs and awaits each operation and its assertions in order.
///
/// Verification checks the entire table and input coverage before calling `perform`.
public func verifyRules<Input, Outcome>(
    _ table: DecisionTable<Input, Outcome>,
    inputs: [Input],
    isolation: isolated (any Actor)? = #isolation,
    perform: @isolated(any) (_ input: Input) async throws -> Outcome,
    expect: @isolated(any) (_ actual: Outcome, _ expected: Outcome) async throws -> Void
) async throws {
    for (input, expected) in try table.rows(for: inputs) {
        try await expect(perform(input), expected)
    }
}

private func verificationRows<each Value, each Input, Outcome: Sendable>(
    _ columns: repeat Column<each Value, each Input>,
    rules: [Rule<Outcome, repeat each Value>]
) throws -> [(inputs: (repeat each Input), expected: Outcome)] {
    let matrix = DecisionMatrix(repeat (each columns).values, rules: rules)
    let rows = try matrix.mapCombinations { indices, expected in
        var position = 0
        func input<V, I>(for column: Column<V, I>) -> I {
            defer { position += 1 }
            return column.inputs[indices[position]]
        }
        return ((repeat input(for: each columns)), expected)
    }
    return try requireDecisionRows(rows)
}

/// Requires a decision table to exercise at least one feasible combination.
func requireDecisionRows<Row>(_ rows: [Row]) throws -> [Row] {
    guard !rows.isEmpty else { throw TestDesignError("There are no executable test cases.") }
    return rows
}
