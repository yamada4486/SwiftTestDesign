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

    @Test
    @MainActor
    func inputsMatchingTheSameRuleAreAllVerifiedInOrder() async {
        let table = DecisionTable(
            conditions: [Self.negative, Self.even],
            rules: [
                .init(conditionValues: [Self.even.any, Self.negative.is(true)], action: "Negative"),
                .init(conditionValues: [Self.negative.is(false), Self.even.is(true)], action: "Nonnegative even"),
                .init(conditionValues: [Self.negative.is(false), Self.even.is(false)], action: "Nonnegative odd")
            ]
        )

        let inputs = [3, -1, 0, -2, 1]
        var verified: [Int] = []
        await #verifyRules(table, inputs: inputs, perform: { number in
            await Task.yield()
            verified.append(number)
            if number < 0 { return "Negative" }
            return number.isMultiple(of: 2) ? "Nonnegative even" : "Nonnegative odd"
        })
        #expect(verified == inputs)
    }

    @Test
    func detectsCombinationsMissingBothARuleAndAnInput() async {
        let table = DecisionTable(
            conditions: [Self.negative],
            rules: [.init(conditionValues: [Self.negative.is(true)], action: "Negative")]
        )

        #expect(throws: TestDesignError.self) { try table.validate() }
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [-1], perform: String.init)
        }
        #expect(failures == ["Invalid decision table: No rule matches the combination (Negative=false)."])
    }

    @Test
    func infeasibleRulesRequireNoInputsAndRejectMatchingInputs() async {
        let table = DecisionTable(Self.negative) {
            RuleRow.otherwise("Accepted")
            RuleRow(true, infeasibleBecause: "The count must be nonnegative.")
        }

        var verified: [Int] = []
        let check = { (number: Int) in
            verified.append(number)
            return "Accepted"
        }
        await #verifyRules(table, inputs: [0], perform: check)
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [0, -1], perform: check)
        }
        #expect(failures == ["Invalid decision table: Input -1 matches infeasible rule R2 (Negative=true). The count must be nonnegative."])
        #expect(verified == [0])
    }

    @Test
    func unresolvedRulesReportTheirNumberAndQuestionEvenWithoutInputs() async {
        let table = DecisionTable(Self.negative) {
            RuleRow.otherwise("Accepted")
            RuleRow(true, unresolvedBecause: "Should a negative count be treated as a return?")
        }

        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [], perform: String.init)
        }
        #expect(failures == ["Invalid decision table: Rule R2 is unresolved for (Negative=true). Should a negative count be treated as a return?"])
    }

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
    func reportsDuplicateInputsAndUndeclaredValues(_ inputs: [Int], _ message: String) async {
        let table = DecisionTable(DecisionCondition("Value", values: [1], evaluating: { (value: Int) in value })) {
            RuleRow.otherwise(0)
        }

        let failures = await verificationFailures {
            await #verifyRules(table, inputs: inputs, perform: { $0 })
        }
        #expect(failures == ["Invalid decision table: \(message)"])
    }

    @Test
    func rejectsOutOfRangeIndicesFromCustomConditionsBeforeRunningAnyCase() async {
        struct IndexedCondition: DecisionTableCondition {
            let domain: any DecisionConditionDomain
            func valueIndex(for input: Int) -> Int { input }
        }

        let table = DecisionTable(
            conditions: [IndexedCondition(domain: Self.even.domain)],
            rules: [.init(conditionValues: [Self.even.any], action: 0)]
        )
        var performed: [Int] = []
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [0, 2], perform: { input in
                performed.append(input)
                return 0
            })
        }

        #expect(failures == ["Invalid decision table: Condition 'Even' returned an out-of-range index 2 for input 2."])
        #expect(performed.isEmpty)
    }

    @Test
    func verificationFailsWhenAllCombinationsAreInfeasible() async throws {
        let table = DecisionTable<Int, String>(Self.negative) {
            RuleRow(true, infeasibleBecause: "Negative inputs are not accepted.")
            RuleRow(false, infeasibleBecause: "Processing of nonnegative inputs is suspended.")
        }

        try table.validate()
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [], perform: String.init)
        }
        #expect(failures == ["Invalid decision table: There are no executable test cases."])
    }
}
