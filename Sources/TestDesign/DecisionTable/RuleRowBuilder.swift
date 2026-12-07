//
//  RuleRowBuilder.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// One row of a decision table, with entries in the order of its columns.
public struct RuleRow<Outcome: Sendable, each Value: Hashable & Sendable>: Sendable {
    private let values: (repeat each Value)?
    private let disposition: RuleDisposition<Outcome>

    /// Specifies the action for the entries in column order.
    /// Each entry uses the column's value type, or `RuleMatch<Value>` for a column
    /// declared with `allowingWildcard()`.
    public init(_ values: repeat each Value, action: Outcome) {
        self.init(values: (repeat each values), disposition: .outcome(action))
    }

    /// Specifies an action with explicitly labeled positional entries.
    public init(matching values: repeat each Value, action: Outcome) {
        self.init(repeat each values, action: action)
    }

    /// Identifies an impossible combination and explains why it cannot occur.
    public init(_ values: repeat each Value, infeasibleBecause reason: String) {
        self.init(values: (repeat each values), disposition: .infeasible(reason))
    }

    /// Records a question that prevents determining the action for this combination.
    public init(_ values: repeat each Value, unresolvedBecause question: String) {
        self.init(values: (repeat each values), disposition: .unresolved(question))
    }

    private init(values: (repeat each Value)?, disposition: RuleDisposition<Outcome>) {
        self.values = values
        self.disposition = disposition
    }

    /// Supplies the outcome when no explicit row matches, including a nil outcome.
    public static func otherwise(_ outcome: Outcome) -> Self {
        Self(values: nil, disposition: .otherwise(outcome))
    }

    func specification(for columns: repeat RuleEntryColumn<each Value>) -> RuleSpecification<Outcome> {
        var entries: [RuleEntry] = []
        if let values {
            for (column, value) in repeat (each columns, each values) {
                entries.append(column.entry(for: value))
            }
        } else {
            for column in repeat each columns { entries.append(column.any) }
        }
        return RuleSpecification(entries: entries, disposition: disposition)
    }
}

/// Adds positional wildcard rows to a decision-table builder.
public protocol RulePatternBuilding {
    /// A row containing a match for each column.
    associatedtype PatternRow
    /// A rule expressed in the value types of the columns.
    associatedtype Row

    /// Converts the positional matches into a rule for the table.
    static func rule(for row: PatternRow) -> Row
}

extension RulePatternBuilding {
    /// Collects a row of positional matches.
    public static func buildExpression(_ row: PatternRow) -> [Row] { [rule(for: row)] }
}

/// Collects the rows of a decision table in their declaration order.
@resultBuilder
public struct RuleRowBuilder<Outcome: Sendable, each Value: Hashable & Sendable> {
    /// Preserves the column types for enum literals and optional actions in each row.
    public static func buildExpression(_ row: RuleRow<Outcome, repeat each Value>) -> [RuleRow<Outcome, repeat each Value>] { [row] }

    /// Includes previously declared rules in their array order.
    public static func buildExpression(_ rows: [RuleRow<Outcome, repeat each Value>]) -> [RuleRow<Outcome, repeat each Value>] { rows }

    /// Collects individual rows and loops in declaration order.
    public static func buildBlock(_ components: [RuleRow<Outcome, repeat each Value>]...) -> [RuleRow<Outcome, repeat each Value>] {
        components.flatMap { $0 }
    }

    /// Collects the rows from each iteration of a loop in order.
    public static func buildArray(_ iterations: [[RuleRow<Outcome, repeat each Value>]]) -> [RuleRow<Outcome, repeat each Value>] {
        iterations.flatMap { $0 }
    }
}
