//
//  DecisionRuleBuilder.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// The expected result for combinations that match none of the explicit rules.
public struct Otherwise<Outcome: Sendable>: Sendable {
    let outcome: Outcome

    /// Supplies a default action, including an optional action whose value is nil.
    public init(_ outcome: Outcome) {
        self.outcome = outcome
    }
}

/// One row of a decision table, with entries in the order of its columns.
public struct Rule<Outcome: Sendable, each Value: Hashable & Sendable>: Sendable {
    private let matches: (repeat DecisionMatch<each Value>)
    private let disposition: RuleDisposition<Outcome>

    /// Specifies the action for an exact combination of column values.
    public init(_ values: repeat each Value, action: Outcome) {
        self.init(matches: repeat .value(each values), disposition: .outcome(action))
    }

    /// Specifies an action using an exact match or a wildcard for every column.
    public init(_ matches: repeat DecisionMatch<each Value>, action: Outcome) {
        self.init(matches: repeat each matches, disposition: .outcome(action))
    }

    /// Specifies an action for a combination containing explicit don't-care entries.
    public init(matching matches: repeat DecisionMatch<each Value>, action: Outcome) {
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

    private init(matches: repeat DecisionMatch<each Value>, disposition: RuleDisposition<Outcome>) {
        self.matches = (repeat each matches)
        self.disposition = disposition
    }

    init(_ fallback: Otherwise<Outcome>) {
        self.init(matches: repeat DecisionMatch<each Value>.any, disposition: .otherwise(fallback.outcome))
    }

    fileprivate init(flattening row: Rule<Outcome, repeat DecisionMatch<each Value>>) {
        func flatten<V>(_ entry: DecisionMatch<DecisionMatch<V>>) -> DecisionMatch<V> {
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
public protocol MatchingRuleBuilding {
    /// A row containing a match for each column.
    associatedtype PatternRow
    /// A rule expressed in the value types of the columns.
    associatedtype Row

    /// Converts the positional matches into a rule for the table.
    static func rule(for row: PatternRow) -> Row
}

extension MatchingRuleBuilding {
    /// Collects a row of positional matches.
    public static func buildExpression(_ row: PatternRow) -> [Row] { [rule(for: row)] }
}

/// Collects the rows of a decision table in their declaration order.
@resultBuilder
public struct DecisionRuleBuilder<Outcome: Sendable, each Value: Hashable & Sendable>: MatchingRuleBuilding {
    public static func rule(for row: Rule<Outcome, repeat DecisionMatch<each Value>>) -> Rule<Outcome, repeat each Value> {
        Rule<Outcome, repeat each Value>(flattening: row)
    }

    /// Preserves the column types for enum literals and optional actions in each row.
    public static func buildExpression(_ row: Rule<Outcome, repeat each Value>) -> [Rule<Outcome, repeat each Value>] { [row] }

    /// Uses the fallback only when no explicit row matches.
    public static func buildExpression(_ fallback: Otherwise<Outcome>) -> [Rule<Outcome, repeat each Value>] {
        [Rule(fallback)]
    }

    /// Collects individual rows and loops in declaration order.
    public static func buildBlock(_ components: [Rule<Outcome, repeat each Value>]...) -> [Rule<Outcome, repeat each Value>] {
        components.flatMap { $0 }
    }

    /// Collects the rows from each iteration of a loop in order.
    public static func buildArray(_ iterations: [[Rule<Outcome, repeat each Value>]]) -> [Rule<Outcome, repeat each Value>] {
        iterations.flatMap { $0 }
    }
}
