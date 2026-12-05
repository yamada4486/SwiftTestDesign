//
//  RuleRowBuilder.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// One row of a decision table, with entries in the order of its columns.
public struct RuleRow<Outcome: Sendable, each Value: Hashable & Sendable>: Sendable {
    private let matches: (repeat RuleMatch<each Value>)
    private let disposition: RuleDisposition<Outcome>

    /// Specifies the action for an exact combination of column values.
    public init(_ values: repeat each Value, action: Outcome) {
        self.init(matches: repeat .value(each values), disposition: .outcome(action))
    }

    /// Specifies an action using an exact match or a wildcard for every column.
    public init(_ matches: repeat RuleMatch<each Value>, action: Outcome) {
        self.init(matches: repeat each matches, disposition: .outcome(action))
    }

    /// Specifies an action for a combination containing explicit don't-care entries.
    public init(matching matches: repeat RuleMatch<each Value>, action: Outcome) {
        self.init(matches: repeat each matches, disposition: .outcome(action))
    }

    /// Identifies an impossible combination and explains why it cannot occur.
    public init(_ values: repeat each Value, infeasibleBecause reason: String) {
        self.init(matches: repeat .value(each values), disposition: .infeasible(reason))
    }

    /// Records a question that prevents determining the action for this combination.
    public init(_ values: repeat each Value, unresolvedBecause question: String) {
        self.init(matches: repeat .value(each values), disposition: .unresolved(question))
    }

    private init(matches: repeat RuleMatch<each Value>, disposition: RuleDisposition<Outcome>) {
        self.matches = (repeat each matches)
        self.disposition = disposition
    }

    /// Supplies the outcome when no explicit row matches, including a nil outcome.
    public static func otherwise(_ outcome: Outcome) -> Self {
        Self(matches: repeat RuleMatch<each Value>.any, disposition: .otherwise(outcome))
    }

    fileprivate init(flattening row: RuleRow<Outcome, repeat RuleMatch<each Value>>) {
        func flatten<V>(_ entry: RuleMatch<RuleMatch<V>>) -> RuleMatch<V> {
            switch entry {
            case .any: .any
            case let .value(match): match
            }
        }
        self.init(matches: repeat flatten(each row.matches), disposition: row.disposition)
    }

    func specification(for columns: repeat ConditionValues<each Value>) -> RuleSpecification<Outcome> {
        var entries: [RuleEntry] = []
        for (column, match) in repeat (each columns, each matches) {
            entries.append(column.entry(matching: match))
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
public struct RuleRowBuilder<Outcome: Sendable, each Value: Hashable & Sendable>: RulePatternBuilding {
    public static func rule(for row: RuleRow<Outcome, repeat RuleMatch<each Value>>) -> RuleRow<Outcome, repeat each Value> {
        RuleRow<Outcome, repeat each Value>(flattening: row)
    }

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
