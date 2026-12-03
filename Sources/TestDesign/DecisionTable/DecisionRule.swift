//
//  DecisionRule.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

enum EntryValue: Sendable {
    case index(Int)
    case any
    case undeclared(String)
}

/// An exact value or a wildcard for one named condition in a decision rule.
public struct DecisionEntry<Input: Sendable>: Sendable {
    let entry: RuleEntry
}

struct RuleEntry: Sendable {
    let condition: any ConditionDomain
    let selection: EntryValue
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

struct RuleSpecification<Outcome: Sendable>: Sendable {
    let entries: [RuleEntry]
    let disposition: RuleDisposition<Outcome>
}

/// A decision rule with exactly one entry per condition in its table.
/// The action can describe several simultaneous return values, side effects, or state changes.
@available(anyAppleOS 26, *)
public struct DecisionRule<let count: Int, Input: Sendable, Outcome: Sendable>: Sendable {
    let specification: RuleSpecification<Outcome>

    /// Creates a rule that associates the condition values with their expected action.
    public init(conditionValues: InlineArray<count, DecisionEntry<Input>>, action: Outcome) {
        self.init(conditionValues: conditionValues, disposition: .outcome(action))
    }

    /// Records a combination the specification rules out, together with its reason.
    public static func infeasible(conditionValues: InlineArray<count, DecisionEntry<Input>>, because reason: String) -> Self {
        Self(conditionValues: conditionValues, disposition: .infeasible(reason))
    }

    /// Records a combination that needs a specification decision before cases can be generated.
    public static func unresolved(conditionValues: InlineArray<count, DecisionEntry<Input>>, question: String) -> Self {
        Self(conditionValues: conditionValues, disposition: .unresolved(question))
    }

    private init(conditionValues: InlineArray<count, DecisionEntry<Input>>, disposition: RuleDisposition<Outcome>) {
        specification = RuleSpecification(entries: (0..<count).map { conditionValues[$0].entry }, disposition: disposition)
    }
}
