//
//  DecisionTableCoverageTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct DecisionTableCoverageTests {
    private static let negative = DecisionCondition<Int, Bool>("Negative", isSatisfiedBy: { $0 < 0 })
    private static let even = DecisionCondition<Int, Bool>("Even", isSatisfiedBy: { $0.isMultiple(of: 2) })

    @available(anyAppleOS 26, *)
    @Test
    @MainActor
    func inputsMatchingTheSameRuleAreAllVerifiedInOrder() async throws {
        let table = DecisionTable(
            conditions: [Self.negative, Self.even],
            rules: [
                .init(conditionValues: [Self.even.any, Self.negative.is(true)], action: "Negative"),
                .init(conditionValues: [Self.negative.is(false), Self.even.is(true)], action: "Nonnegative even"),
                .init(conditionValues: [Self.negative.is(false), Self.even.is(false)], action: "Nonnegative odd")
            ]
        )

        var observations: [(String, String)] = []
        try await verifyRules(table, inputs: [3, -1, 0, -2, 1]) { number in
            await Task.yield()
            return String(number)
        } expect: { actual, expected in
            observations.append((actual, expected))
        }
        #expect(observations.elementsEqual([
            ("3", "Nonnegative odd"), ("-1", "Negative"), ("0", "Nonnegative even"), ("-2", "Negative"), ("1", "Nonnegative odd")
        ], by: ==))
    }

    @available(anyAppleOS 26, *)
    @Test
    func detectsCombinationsMissingBothARuleAndAnInput() {
        let table = DecisionTable(
            conditions: [Self.negative],
            rules: [.init(conditionValues: [Self.negative.is(true)], action: "Negative")]
        )

        #expect(throws: TestDesignError.self) { try table.validate() }
        #expect(throws: TestDesignError.self) { try verifyRules(table, inputs: [-1], perform: String.init) { _, _ in } }
    }

    @Test
    func infeasibleRulesRequireNoInputsAndRejectMatchingInputs() throws {
        let table = DecisionTable(Self.negative) {
            Otherwise("Accepted")
            Rule(true, infeasibleBecause: "The count must be nonnegative.")
        }

        var verified: [String] = []
        try verifyRules(table, inputs: [0], perform: String.init) { actual, expected in
            verified.append("\(actual) -> \(expected)")
        }
        #expect(verified == ["0 -> Accepted"])
        #expect(throws: TestDesignError.self) { try verifyRules(table, inputs: [0, -1], perform: String.init) { _, _ in } }
    }

    @Test
    func unresolvedRulesReportTheirNumberAndQuestionEvenWithoutInputs() {
        let table = DecisionTable(Self.negative) {
            Otherwise("Accepted")
            Rule(true, unresolvedBecause: "Should a negative count be treated as a return?")
        }

        #expect {
            try verifyRules(table, inputs: [1], perform: String.init) { _, _ in }
        } throws: { error in
            guard let diagnostic = error as? TestDesignError else { return false }
            return diagnostic.description.contains("R2") && diagnostic.description.contains("Should a negative count be treated as a return?")
        }
    }

    @available(anyAppleOS 26, *)
    @Test
    func rejectsForeignAndRepeatedConditionsRegardlessOfTheirNames() {
        let other = DecisionCondition<Int, Bool>("Even", isSatisfiedBy: { $0.isMultiple(of: 2) })
        let foreign = DecisionTable(
            conditions: [Self.even],
            rules: [.init(conditionValues: [other.any], action: 0)]
        )
        let repeated = DecisionTable(
            conditions: [Self.even, Self.negative],
            rules: [.init(conditionValues: [Self.even.any, Self.even.any], action: 0)]
        )

        #expect(throws: TestDesignError.self) { try foreign.validate() }
        #expect(throws: TestDesignError.self) { try repeated.validate() }
    }

    @Test(arguments: [
        ([1, 1], "Input 1 appears more than once in the test data."),
        ([1, 2], "Condition 'Value' produced the undeclared value 2 for input 2.")
    ])
    func reportsDuplicateInputsAndUndeclaredValues(_ inputs: [Int], _ message: String) {
        let table = DecisionTable(Condition("Value", values: [1], evaluating: { (value: Int) in value })) {
            Otherwise(0)
        }

        #expect(throws: TestDesignError(message)) { try verifyRules(table, inputs: inputs, perform: { $0 }) { _, _ in } }
    }

    @Test
    func verificationFailsWhenAllCombinationsAreInfeasible() throws {
        let table = DecisionTable<Int, String>(Self.negative) {
            Rule(true, infeasibleBecause: "Negative inputs are not accepted.")
            Rule(false, infeasibleBecause: "Processing of nonnegative inputs is suspended.")
        }

        try table.validate()
        #expect(throws: TestDesignError("There are no executable test cases.")) {
            try verifyRules(table, inputs: [], perform: String.init) { _, _ in }
        }
    }
}
