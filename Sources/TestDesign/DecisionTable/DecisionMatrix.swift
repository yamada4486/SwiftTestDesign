//
//  DecisionMatrix.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

struct DecisionCase<Inputs, Outcome> {
    let inputs: Inputs
    let expected: Outcome
    let describe: () -> String
}

struct RuleSpecification<Outcome: Sendable>: Sendable {
    let entries: [RuleEntry]
    let disposition: RuleDisposition<Outcome>
}

struct DecisionMatrix<Outcome: Sendable>: Sendable {
    private let conditions: [any RuleColumnDomain]
    private let rules: [RuleSpecification<Outcome>]

    init(conditions: [any RuleColumnDomain], rules: [RuleSpecification<Outcome>]) {
        self.conditions = conditions
        self.rules = rules
    }

    func cases<Inputs>(inputsAt: ([Int]) -> Inputs) throws -> [DecisionCase<Inputs, Outcome>] {
        var cases: [DecisionCase<Inputs, Outcome>] = []
        try visitCombinations(matching: rulePatterns()) { indices, rule, outcome in
            cases.append(DecisionCase(inputs: inputsAt(indices), expected: outcome) {
                caseDescription(indices, rule: rule)
            })
        }
        guard !cases.isEmpty else { throw TestDesignError("There are no executable test cases.") }
        return cases
    }
}

private extension DecisionMatrix {
    func caseDescription(_ indices: [Int], rule: Int) -> String {
        "\(ruleName(at: rule)) (\(description(of: indices)))"
    }

    func ruleName(at index: Int) -> String {
        "R\(index + 1)"
    }

    func rulePatterns() throws -> [[Int?]] {
        try requireConditionNames(conditions.map(\.name))
        guard !rules.isEmpty else { throw TestDesignError("The table must declare at least one rule.") }
        guard rules.filter({ $0.disposition.isFallback }).count <= 1 else { throw TestDesignError("The table declares more than one fallback rule.") }
        for condition in conditions { try condition.validate() }
        return try rules.indices.map(pattern(forRuleAt:))
    }

    /// Returns the value index or wildcard for each condition, in table order.
    func pattern(forRuleAt index: Int) throws -> [Int?] {
        let rule = rules[index]
        let name = ruleName(at: index)
        switch rule.disposition {
        case .outcome, .otherwise: break
        case let .infeasible(reason): try requireText(reason, context: "The reason for marking rule \(name) infeasible")
        case let .unresolved(question): try requireText(question, context: "The question for unresolved rule \(name)")
        }
        return try zip(conditions, rule.entries).map { condition, entry in
            switch entry {
            case let .index(index): return index
            case .any: return nil
            case let .undeclared(value): throw TestDesignError("Rule \(name) uses the undeclared value \(value) for condition '\(condition.name)'.")
            }
        }
    }

    /// Visits every feasible combination in column and value declaration order.
    func visitCombinations(
        matching patterns: [[Int?]],
        _ visitOutcome: ([Int], Int, Outcome) -> Void
    ) throws {
        var combination: [Int] = []
        func visit(_ depth: Int, remaining: [Int]) throws {
            if depth == conditions.count {
                let index = try uniqueRuleIndex(for: combination, indices: remaining)
                switch rules[index].disposition {
                case let .outcome(outcome), let .otherwise(outcome):
                    visitOutcome(combination, index, outcome)
                case .infeasible: break
                case let .unresolved(question):
                    throw TestDesignError("Rule \(ruleName(at: index)) is unresolved for (\(description(of: combination))). \(question)")
                }
                return
            }
            let unrestricted = remaining.allSatisfy { patterns[$0][depth] == nil }
            for index in conditions[depth].labels.indices {
                let next = unrestricted ? remaining : remaining.filter { patterns[$0][depth] == nil || patterns[$0][depth] == index }
                combination.append(index)
                try visit(depth + 1, remaining: next)
                combination.removeLast()
            }
        }
        try visit(0, remaining: Array(rules.indices))
    }

    func uniqueRuleIndex(for combination: [Int], indices matches: [Int]) throws -> Int {
        guard let index = matches.first else {
            throw TestDesignError("No rule matches the combination (\(description(of: combination))).")
        }
        if matches.count == 1 { return index }
        let explicit = matches.filter { !rules[$0].disposition.isFallback }
        if explicit.count == 1 { return explicit[0] }
        let names = explicit.map(ruleName(at:)).joined(separator: ", ")
        throw TestDesignError("Multiple rules (\(names)) match the combination (\(description(of: combination))).")
    }

    func description(of combination: [Int]) -> String {
        zip(conditions, combination).map { condition, index in
            "\(condition.name)=\(condition.labels[index])"
        }.joined(separator: ", ")
    }

    /// Throws a validation error naming `context` if `value` is empty or entirely whitespace.
    func requireText(_ value: String, context: String) throws {
        guard !value.allSatisfy(\.isWhitespace) else { throw TestDesignError("\(context) must contain at least one non-whitespace character.") }
    }

    /// Requires at least one name and checks that each name is nonblank and unique.
    func requireConditionNames(_ names: [String]) throws {
        guard !names.isEmpty else { throw TestDesignError("The table must declare at least one condition.") }
        var seen = Set<String>()
        for name in names {
            try requireText(name, context: "Each condition name")
            guard seen.insert(name).inserted else { throw TestDesignError("More than one condition is named '\(name)'.") }
        }
    }
}
