//
//  RuleRow.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// One row of a decision table, with entries in the order of its columns.
public struct RuleRow<Outcome: Sendable, each Value: Hashable & Sendable>: Sendable {
    let values: (repeat each Value)?
    let disposition: RuleDisposition<Outcome>

    /// Supplies the expected outcome for the entries in column order.
    ///
    /// Each entry uses the column's value type, or `RuleMatch<Value>` for a column
    /// declared with `allowingWildcard()`.
    public init(_ values: repeat each Value, action: Outcome) {
        self.init(values: (repeat each values), disposition: .outcome(action))
    }

    /// Skips matching combinations and records the reason they cannot occur.
    public init(_ values: repeat each Value, infeasibleBecause reason: String) {
        self.init(values: (repeat each values), disposition: .infeasible(reason))
    }

    /// Fails validation with the supplied question when a combination matches this row.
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
}

enum RuleDisposition<Outcome: Sendable>: Sendable {
    case outcome(Outcome)
    case otherwise(Outcome)
    case infeasible(String)
    case unresolved(String)

    var isFallback: Bool {
        if case .otherwise = self { return true }
        return false
    }
}
