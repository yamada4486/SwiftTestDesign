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
    let matches: [RuleMatch<Value>]
    let disposition: RuleDisposition<Outcome>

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
}
