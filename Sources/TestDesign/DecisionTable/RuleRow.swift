//
//  RuleRow.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// One row of a decision table, with entries in the order of its columns.
///
/// Use `values:` for one exact combination. Use `valuesMatching:` with a
/// ``RuleMatch`` for each column to cover several combinations in one row.
/// Both forms use the same column value types and can appear in the same collection.
public struct RuleRow<Outcome: Sendable, each Value: Hashable & Sendable>: Sendable {
    private let matches: (repeat RuleMatch<each Value>)
    let disposition: RuleDisposition<Outcome>

    /// Supplies the expected outcome for one exact combination of column values.
    public init(values: repeat each Value, action: Outcome) {
        self.init(valuesMatching: repeat .value(each values), action: action)
    }

    /// Supplies the expected outcome for every combination that matches this row.
    ///
    /// Use `.value(...)` for an exact match or `.any` to accept every declared
    /// value of a column. For an optional column, `.value(nil)` matches only nil.
    public init(valuesMatching matches: repeat RuleMatch<each Value>, action: Outcome) {
        self.init(matches: (repeat each matches), disposition: .outcome(action))
    }

    /// Skips one exact combination and records why it cannot occur.
    public init(values: repeat each Value, infeasibleBecause reason: String) {
        self.init(valuesMatching: repeat .value(each values), infeasibleBecause: reason)
    }

    /// Skips matching combinations and records the reason they cannot occur.
    public init(valuesMatching matches: repeat RuleMatch<each Value>, infeasibleBecause reason: String) {
        self.init(matches: (repeat each matches), disposition: .infeasible(reason))
    }

    /// Fails validation with the supplied question for one exact combination.
    public init(values: repeat each Value, unresolvedBecause question: String) {
        self.init(valuesMatching: repeat .value(each values), unresolvedBecause: question)
    }

    /// Fails validation with the supplied question when a combination matches this row.
    public init(valuesMatching matches: repeat RuleMatch<each Value>, unresolvedBecause question: String) {
        self.init(matches: (repeat each matches), disposition: .unresolved(question))
    }

    private init(matches: (repeat RuleMatch<each Value>), disposition: RuleDisposition<Outcome>) {
        self.matches = matches
        self.disposition = disposition
    }

    /// Supplies the outcome when no explicit row matches, including a nil outcome.
    public static func otherwise(_ outcome: Outcome) -> Self {
        Self(matches: (repeat RuleMatch<each Value>.any), disposition: .otherwise(outcome))
    }
}

protocol RuleRowContent<Fields, Outcome>: Sendable {
    associatedtype Fields: Sendable
    associatedtype Outcome: Sendable
    var disposition: RuleDisposition<Outcome> { get }
}

extension RuleRow: RuleRowContent {
    typealias Fields = (repeat each Value)

    func pattern(in domains: repeat ConditionValues<each Value>, ruleName: String) throws -> [Int?] {
        var indices: [Int?] = []
        for (domain, match) in repeat (each domains, each matches) {
            switch match {
            case .any: indices.append(nil)
            case let .value(value): indices.append(try domain.index(of: value, in: ruleName))
            }
        }
        return indices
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
