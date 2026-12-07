//
//  RuleArrayRow.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// A positional rule for columns supplied as a Swift array of a single column type.
///
/// The number of entries is checked against the number of columns before execution.
public struct RuleArrayRow<Value: Hashable & Sendable, Outcome: Sendable>: Sendable {
    private let matches: [RuleMatch<Value>]
    private let disposition: RuleDisposition<Outcome>

    /// Supplies one exact match or wildcard per column, in array order.
    public init(_ matches: [RuleMatch<Value>], action: Outcome) {
        self.init(matches, disposition: .outcome(action))
    }

    /// Identifies a combination that cannot occur.
    public init(_ matches: [RuleMatch<Value>], infeasibleBecause reason: String) {
        self.init(matches, disposition: .infeasible(reason))
    }

    /// Identifies a combination that needs a specification decision.
    public init(_ matches: [RuleMatch<Value>], unresolvedBecause question: String) {
        self.init(matches, disposition: .unresolved(question))
    }

    /// Supplies the outcome when no explicit row matches.
    public static func otherwise(_ outcome: Outcome) -> Self {
        Self([], disposition: .otherwise(outcome))
    }

    private init(_ matches: [RuleMatch<Value>], disposition: RuleDisposition<Outcome>) {
        self.matches = matches
        self.disposition = disposition
    }

    fileprivate func specification(for columns: [RuleEntryColumn<Value>], number: Int) throws -> RuleSpecification<Outcome> {
        let entries: [RuleEntry]
        if disposition.isFallback {
            entries = columns.map(\.any)
        } else {
            guard matches.count == columns.count else {
                throw TestDesignError("Rule R\(number) requires one entry per column (expected \(columns.count), found \(matches.count)).")
            }
            entries = zip(columns, matches).map { $0.entry(matching: $1) }
        }
        return RuleSpecification(entries: entries, disposition: disposition)
    }
}

func decisionCases<Value, Input, Outcome>(
    columns: [RuleColumn<Value, Input>], rows: [RuleArrayRow<Value, Outcome>]
) throws -> [DecisionCase<[Input], Outcome>] {
    let rowColumns = columns.map(\.rowColumn)
    let specifications = try rows.enumerated().map { index, row in
        try row.specification(for: rowColumns, number: index + 1)
    }
    let matrix = DecisionMatrix(conditions: rowColumns.map(\.domain), rules: specifications)
    return try matrix.cases { indices in
        zip(columns, indices).map { $0.inputs[$1] }
    }
}
