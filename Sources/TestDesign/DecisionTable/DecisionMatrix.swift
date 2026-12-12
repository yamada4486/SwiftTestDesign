//
//  DecisionMatrix.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

struct DecisionCase<Inputs, Outcome> {
    let inputs: Inputs
    let expected: Outcome
    let ruleDescription: String
}

struct DecisionMatrix<Table: RuleTable> {
    private let columns: RuleTableColumns<Table>
    private let rules: [RuleTableRow<Table>]

    init(_ table: Table) {
        columns = table.columns.ruleColumns
        rules = Array(table.rows)
    }

    func validate() throws {
        try forEachMatch { _ in }
    }

    /// Validates every combination before yielding any cases in column value order.
    func cases() throws -> some Sequence<DecisionCase<Table.Inputs, Table.Outcome>> {
        var matches: [Match] = []
        try forEachMatch { matches.append($0) }
        return matches.lazy.map { match in
            DecisionCase(
                inputs: columns.inputsAt(match.indices),
                expected: match.outcome,
                ruleDescription: "\(ruleName(at: match.rule)) (\(description(of: match.indices)))"
            )
        }
    }
}

private extension DecisionMatrix {
    typealias Match = (indices: [Int], rule: Int, outcome: Table.Outcome)

    /// Visits executable combinations as it checks coverage, overlaps, and unresolved rules.
    func forEachMatch(_ visitMatch: (Match) -> Void) throws {
        let patterns = try rulePatterns()
        var hasExecutableCase = false
        var combination: [Int] = []
        func visit(_ depth: Int, remaining: [Int]) throws {
            if depth == columns.domains.count {
                let index = try uniqueRuleIndex(for: combination, indices: remaining)
                switch rules[index].disposition {
                case let .outcome(outcome), let .otherwise(outcome):
                    hasExecutableCase = true
                    visitMatch((combination, index, outcome))
                case .infeasible: break
                case let .unresolved(question):
                    throw TestDesignError("Rule \(ruleName(at: index)) is unresolved for (\(description(of: combination))). \(question)")
                }
                return
            }
            let unrestricted = remaining.allSatisfy { patterns[$0][depth] == nil }
            for index in columns.domains[depth].labels.indices {
                let next = unrestricted ? remaining : remaining.filter { patterns[$0][depth] == nil || patterns[$0][depth] == index }
                combination.append(index)
                try visit(depth + 1, remaining: next)
                combination.removeLast()
            }
        }
        try visit(0, remaining: Array(rules.indices))
        guard hasExecutableCase else { throw TestDesignError("There are no executable test cases.") }
    }

    func ruleName(at index: Int) -> String {
        "R\(index + 1)"
    }

    func rulePatterns() throws -> [[Int?]] {
        try requireConditionNames()
        guard !rules.isEmpty else { throw TestDesignError("The table must declare at least one rule.") }
        guard rules.filter({ $0.disposition.isFallback }).count <= 1 else { throw TestDesignError("The table declares more than one fallback rule.") }
        for condition in columns.domains { try condition.validate() }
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
        return try columns.pattern(rule.content, name)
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
        zip(columns.domains, combination).map { condition, index in
            "\(condition.name)=\(condition.labels[index])"
        }.joined(separator: ", ")
    }

    /// Throws a validation error naming `context` if `value` is empty or entirely whitespace.
    func requireText(_ value: String, context: String) throws {
        guard !value.allSatisfy(\.isWhitespace) else { throw TestDesignError("\(context) must contain at least one non-whitespace character.") }
    }

    /// Requires at least one name and checks that each name is nonblank and unique.
    func requireConditionNames() throws {
        guard !columns.domains.isEmpty else { throw TestDesignError("The table must declare at least one condition.") }
        var seen = Set<String>()
        for column in columns.domains {
            try requireText(column.name, context: "Each condition name")
            guard seen.insert(column.name).inserted else { throw TestDesignError("More than one condition is named '\(column.name)'.") }
        }
    }
}
