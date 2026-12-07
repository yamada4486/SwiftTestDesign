//
//  DecisionTable.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A specification of the outcome expected for each feasible combination of conditions.
///
/// Each decision rule supplies one entry per condition. Use `validate()` to review
/// the complete table, then supply concrete test inputs to exercise its rules.
public struct DecisionTable<Input: Hashable & Sendable, Outcome: Sendable>: Sendable {
    private let conditions: [any DecisionTableCondition<Input>]
    private let matrix: DecisionMatrix<Outcome>

    /// Declares named columns and an ordered list of rules in the same column order.
    public init<each Value>(
        _ columns: repeat DecisionCondition<Input, each Value>,
        @RuleRowBuilder<Outcome, repeat each Value> rules: () -> [RuleRow<Outcome, repeat each Value>]
    ) {
        var conditions: [any DecisionTableCondition<Input>] = []
        for column in repeat each columns { conditions.append(column) }
        let specifications = rules().map { row in
            let entries = ruleEntries(for: row.values, columns: repeat (each columns).rowColumn)
            return RuleSpecification(entries: entries, disposition: row.disposition)
        }
        self.init(conditions: conditions, specifications: specifications)
    }

    /// Declares rules whose entries identify their conditions in any order, with the width checked at compile time.
    public init<let count: Int>(
        conditions: InlineArray<count, any DecisionTableCondition<Input>>,
        rules: [DecisionRule<count, Input, Outcome>]
    ) {
        self.init(conditions: (0..<count).map { conditions[$0] }, specifications: rules.map(\.specification))
    }

    private init(conditions: [any DecisionTableCondition<Input>], specifications: [RuleSpecification<Outcome>]) {
        self.conditions = conditions
        matrix = DecisionMatrix(conditions: conditions.map(\.domain), rules: specifications)
    }

    /// Checks that the rules account for every combination of declared values.
    ///
    /// A combination can match one explicit rule or use the fallback. An
    /// infeasible rule accounts for a combination that cannot occur.
    ///
    /// - Throws: A `TestDesignError` if a declaration is invalid, a combination
    ///   has no matching rule, explicit rules overlap, or a rule is unresolved.
    public func validate() throws {
        try matrix.validate()
    }

    func rows(for inputs: [Input]) throws -> [DecisionCase<Input, Outcome>] {
        try matrix.rows(for: inputs) { input in
            try conditions.map { condition in
                let index = try condition.valueIndex(for: input)
                guard condition.domain.labels.indices.contains(index) else {
                    throw TestDesignError("Condition '\(condition.domain.name)' returned an out-of-range index \(index) for input \(input).")
                }
                return index
            }
        }
    }
}
