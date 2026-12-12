//
//  RuleTable.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// The input, row entries, and comparison shared by a rule table's declarations.
public protocol RuleTableOperation {
    /// The representative inputs in column order. A single column uses its input type directly.
    associatedtype Inputs: Sendable

    /// The column value types in declaration order, before mapping them to inputs.
    /// A row's use of `valuesMatching:` does not change these types.
    associatedtype Fields: Sendable = Inputs

    /// The value returned by the operation under test.
    associatedtype Actual

    /// The expected outcome supplied by a row's `action:` argument or fallback.
    /// Defaults to the operation's result type.
    associatedtype Outcome: Sendable = Actual

    /// Runs the operation for one feasible combination of representative inputs.
    nonisolated(nonsending) func perform(_ inputs: Inputs) async throws -> Actual

    /// Compares the operation's result with the matching row's expected outcome.
    nonisolated(nonsending) func expect(_ actual: Actual, _ expected: Outcome) async throws -> Bool
}

extension RuleTableOperation where Actual == Outcome, Outcome: Equatable {
    /// Compares the actual and expected values using equality.
    public func expect(_ actual: Actual, _ expected: Outcome) -> Bool {
        actual == expected
    }
}

/// A decision table whose columns generate test inputs and whose rows specify the expected outcomes.
///
/// Declare one ``RuleColumn`` per line in `columns` and one ``RuleRow`` per line in `rows`.
/// Use `values:` for an exact combination or `valuesMatching:` for a row with wildcards.
/// Implement `perform(_:)` to test each case. Implement `expect(_:_:)` for a custom comparison.
/// Both methods support synchronous, asynchronous, and throwing implementations.
/// Call `await #verifyRules(table)` to validate coverage and execute each feasible combination
/// in column value order. Call ``validate()`` to check the declarations on their own.
public protocol RuleTable: RuleTableOperation {
    /// The concrete column declaration inferred from the column builder.
    associatedtype Columns: RuleColumnContent<Self>

    /// The concrete row declaration inferred from the row builder.
    associatedtype Rows: RuleRows

    /// The columns and the representative input for each condition value.
    @RuleColumnBuilder<Self> var columns: Columns { get }

    /// The rules that assign outcomes or explain infeasible and unresolved combinations.
    @RuleTableRowBuilder<Self> var rows: Rows { get }
}

extension RuleTable {
    /// Write `some RuleColumns` for the result of the table's column declaration.
    public typealias RuleColumns = RuleColumnContent<Self>

    /// Write `some RuleRows` for the result of the table's row declaration.
    public typealias RuleRows = Collection<RuleTableRow<Self>>

    /// Checks column values, rule coverage, and overlaps.
    ///
    /// Throws a ``TestDesignError`` for invalid declarations, an unresolved combination,
    /// or a table with no executable cases. Validation does not call `perform(_:)` or `expect(_:_:)`.
    public func validate() throws {
        try DecisionMatrix(self).validate()
    }
}
