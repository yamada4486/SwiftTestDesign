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

struct DecisionMatrix<Outcome: Sendable>: Sendable {
    private let conditions: [any DecisionConditionDomain]
    private let rules: [RuleSpecification<Outcome>]

    init(conditions: [any DecisionConditionDomain], rules: [RuleSpecification<Outcome>]) {
        self.conditions = conditions
        self.rules = rules
    }

    func validate() throws {
        try visitCombinations(matching: rulePatterns(), expandingWildcards: false) { _, _, _ in }
    }

    func cases<Inputs>(inputsAt: ([Int]) -> Inputs) throws -> [DecisionCase<Inputs, Outcome>] {
        var cases: [DecisionCase<Inputs, Outcome>] = []
        try visitCombinations(matching: rulePatterns(), expandingWildcards: true) { indices, rule, outcome in
            cases.append(DecisionCase(inputs: inputsAt(indices), expected: outcome) {
                caseDescription(indices, rule: rule)
            })
        }
        return try requireDecisionRows(cases)
    }

    func rows<Input: Hashable>(for inputs: [Input], classify: (Input) throws -> [Int]) throws -> [DecisionCase<Input, Outcome>] {
        let patterns = try rulePatterns()
        var untestedRules = Set<Int>()
        try visitCombinations(matching: patterns, expandingWildcards: false) { _, rule, _ in
            untestedRules.insert(rule)
        }
        var seen = Set<Input>()
        let rows = try inputs.map { input in
            guard input == input else { throw TestDesignError("Input \(input) does not compare equal to itself.") }
            guard seen.insert(input).inserted else { throw TestDesignError("Input \(input) appears more than once in the test data.") }
            let combination = try classify(input)
            let index = try uniqueRuleIndex(for: combination, matching: patterns)
            let name = ruleName(at: index)
            let disposition = rules[index].disposition
            switch disposition {
            case let .outcome(outcome), let .otherwise(outcome):
                untestedRules.remove(index)
                return DecisionCase(inputs: input, expected: outcome) { caseDescription(combination, rule: index) }
            case let .infeasible(reason):
                throw TestDesignError("Input \(input) matches infeasible rule \(name) (\(description(of: combination))). \(reason)")
            case let .unresolved(question):
                throw TestDesignError("Rule \(name) is unresolved for (\(description(of: combination))). \(question)")
            }
        }
        if let index = untestedRules.min() {
            throw TestDesignError("No test input matches rule \(ruleName(at: index)) (\(description(of: patterns[index]))).")
        }
        return try requireDecisionRows(rows)
    }
}

extension DecisionMatrix {
    init<each Value>(_ conditions: repeat RuleEntryColumn<each Value>, rules: [RuleRow<Outcome, repeat each Value>]) {
        var domains: [any DecisionConditionDomain] = []
        for condition in repeat each conditions { domains.append(condition.domain) }
        self.init(conditions: domains, rules: rules.map { $0.specification(for: repeat each conditions) })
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
        var entries: [ObjectIdentifier: EntryValue] = [:]
        for entry in rule.entries {
            guard conditions.contains(where: { $0 === entry.condition }) else {
                throw TestDesignError("Rule \(name) refers to a condition '\(entry.condition.name)' that this table does not declare.")
            }
            guard entries.updateValue(entry.selection, forKey: ObjectIdentifier(entry.condition)) == nil else {
                throw TestDesignError("Rule \(name) contains more than one entry for condition '\(entry.condition.name)'.")
            }
        }
        switch rule.disposition {
        case .outcome, .otherwise: break
        case let .infeasible(reason): try requireText(reason, context: "The reason for marking rule \(name) infeasible")
        case let .unresolved(question): try requireText(question, context: "The question for unresolved rule \(name)")
        }
        return try conditions.map { condition in
            guard let entry = entries[ObjectIdentifier(condition)] else {
                throw TestDesignError("Rule \(name) is missing an entry for condition '\(condition.name)'.")
            }
            switch entry {
            case let .index(index): return index
            case .any: return nil
            case let .undeclared(value): throw TestDesignError("Rule \(name) uses the undeclared value \(value) for condition '\(condition.name)'.")
            }
        }
    }

    /// When only checking coverage, visits one value for a column if every remaining rule accepts all its values.
    func visitCombinations(
        matching patterns: [[Int?]], expandingWildcards: Bool,
        _ visitOutcome: ([Int], Int, Outcome) throws -> Void
    ) throws {
        var combination: [Int] = []
        func visit(_ depth: Int, remaining: [Int]) throws {
            if depth == conditions.count {
                let index = try uniqueRuleIndex(for: combination, indices: remaining)
                switch rules[index].disposition {
                case let .outcome(outcome), let .otherwise(outcome):
                    try visitOutcome(combination, index, outcome)
                case .infeasible: break
                case let .unresolved(question):
                    throw TestDesignError("Rule \(ruleName(at: index)) is unresolved for (\(description(of: combination))). \(question)")
                }
                return
            }
            let unrestricted = remaining.allSatisfy { patterns[$0][depth] == nil }
            let end = unrestricted && !expandingWildcards ? 1 : conditions[depth].labels.count
            for index in 0..<end {
                let next = unrestricted ? remaining : remaining.filter { patterns[$0][depth] == nil || patterns[$0][depth] == index }
                combination.append(index)
                try visit(depth + 1, remaining: next)
                combination.removeLast()
            }
        }
        try visit(0, remaining: Array(rules.indices))
    }

    func uniqueRuleIndex(for combination: [Int], matching patterns: [[Int?]]) throws -> Int {
        let matches = rules.indices.filter { index in
            zip(patterns[index], combination).allSatisfy { $0 == nil || $0 == $1 }
        }
        return try uniqueRuleIndex(for: combination, indices: matches)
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

    func description(of pattern: [Int?]) -> String {
        zip(conditions, pattern).map { condition, index in
            let value = index.map { condition.labels[$0] } ?? "any"
            return "\(condition.name)=\(value)"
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

/// Requires a decision table to exercise at least one feasible combination.
private func requireDecisionRows<Row>(_ rows: [Row]) throws -> [Row] {
    guard !rows.isEmpty else { throw TestDesignError("There are no executable test cases.") }
    return rows
}
