//
//  RuleTableTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct RuleTableTests {
    @Test
    func combinesLoopGeneratedRulesWithSurroundingRules() throws {
        var outcomes: [Int] = []
        try verifyRules(Column("Member", values: [true, false]), Column("Books", values: [1, 2, 3])) {
            Rule(true, 1, action: 10)
            for count in [2, 3] {
                Rule(true, count, action: 20)
                Rule(false, count, action: 30)
            }
            Otherwise(0)
        } perform: { _, count in count } expect: { _, expected in
            outcomes.append(expected)
        }

        #expect(outcomes == [10, 20, 20, 0, 30, 30])
    }

    @Test
    func anEmptyLoopLeavesAnUncoveredCaseThatFailsBeforeExecution() {
        var performed: [Int] = []
        #expect(throws: TestDesignError("No rule matches the combination (Books=2).")) {
            try verifyRules(Column("Books", values: [1, 2])) {
                Rule(1, action: 10)
                for count in [Int]() {
                    Rule(count, action: 20)
                }
            } perform: { count in
                performed.append(count)
                return count
            } expect: { _, _ in }
        }
        #expect(performed.isEmpty)
    }

    @Test
    func passesMappedRepresentativeInputsToTheAsyncOperation() async throws {
        let readings = Readings()
        try await verifyRules(Column("Length (m)", values: [1, 2, 3]) { $0 * 100 }) {
            Rule(1, action: 100)
            Rule(2, action: 200)
            Rule(3, action: 300)
        } perform: { centimeters in
            await readings.record(centimeters)
        } expect: { actual, expected in
            #expect(actual == expected)
        }

        #expect(await readings.centimeters == [100, 200, 300])
    }

    @Test
    func appliesExplicitAndFallbackRulesInColumnDeclarationOrder() throws {
        var inputs: [(String, Int)] = []
        var outcomes: [Int] = []

        try verifyRules(
            Column("Member", yes: "has a card", no: "no card"),
            Column("Books", values: [3, 1, 2])
        ) {
            Rule(.any, 3, action: 30)
            Rule(true, 1, action: 10)
            Otherwise(0)
        } perform: { membership, count in
            inputs.append((membership, count))
            return count
        } expect: { _, expected in
            outcomes.append(expected)
        }

        let expectedInputs = [
            ("has a card", 3), ("has a card", 1), ("has a card", 2),
            ("no card", 3), ("no card", 1), ("no card", 2)
        ]
        #expect(inputs.elementsEqual(expectedInputs, by: ==))
        #expect(outcomes == [30, 10, 0, 30, 0, 0])
    }

    @Test
    func stringAndFloatingPointLiteralsMatchExactValuesAlongsideWildcards() throws {
        let editionNumber = 2
        var outcomes: [Int] = []
        try verifyRules(
            Column("Edition", values: ["Standard", "Edition 2"]),
            Column("Weight (kg)", values: [0.5, 1.5]),
            Column("Gift wrapped", values: [false, true])
        ) {
            Rule("Standard", 0.5, .any, action: 1)
            Rule("Edition \(editionNumber)", .any, true, action: 2)
            Otherwise(0)
        } perform: { _, _, _ in 0 } expect: { _, expected in
            outcomes.append(expected)
        }

        #expect(outcomes == [1, 1, 0, 0, 0, 2, 0, 2])
    }

    @Test
    func matchesCharacterUnicodeScalarAndFloatLiteralsByColumnType() throws {
        var outcomes: [Int] = []
        try verifyRules(
            Column("Suit", values: ["♥️", "♠️"] as [Character]),
            Column("Grade", values: ["A", "B"] as [Unicode.Scalar]),
            Column("Multiplier", values: [0.5, 1.5] as [Float])
        ) {
            Rule("♥️", "A", .any, action: 1)
            Rule(.any, "B", 1.5, action: 2)
            Otherwise(0)
        } perform: { _, _, _ in 0 } expect: { _, expected in
            outcomes.append(expected)
        }

        #expect(outcomes == [1, 1, 0, 2, 0, 0, 0, 2])
    }

    @Test
    func wildcardsMatchAllOptionalValuesAndExplicitNilMatchesOnlyNil() throws {
        var outcomes: [Int] = []
        try verifyRules(Column("Member", values: [true, false]), Column("Books", values: [nil, 1])) {
            Rule(true, .any, action: 10)
            Rule(false, .value(nil), action: 20)
            Otherwise(30)
        } perform: { _, _ in 0 } expect: { _, expected in
            outcomes.append(expected)
        }
        #expect(outcomes == [10, 10, 20, 30])
    }

    @Test(arguments: [(nil, 7), (7, nil)] as [(Int?, Int?)])
    func singleColumnTablesAcceptNilForExplicitAndFallbackOutcomes(_ action: Int?, _ fallback: Int?) throws {
        try verifyRules(Column("Saved", values: [false, true])) {
            Rule(true, action: action)
            Otherwise(fallback)
        } perform: { saved in
            saved ? action : fallback
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }

    @Test
    func reportsTheUncoveredColumnNameAndValueWhenThereIsNoFallback() {
        #expect {
            try verifyRules(Column("Books", values: [1, 2])) {
                Rule(1, action: 10)
            } perform: { $0 } expect: { _, _ in }
        } throws: { error in
            guard let error = error as? TestDesignError else { return false }
            return ["Books", "2"].allSatisfy(error.description.contains)
        }
    }

    @Test
    func rejectsOverlappingExplicitRulesEvenWithAFallback() {
        #expect(throws: TestDesignError.self) {
            try verifyRules(Column("Member", values: [true, false]), Column("Books", values: [1, 2])) {
                Rule(.any, 1, action: 10)
                Rule(true, 1, action: 20)
                Otherwise(0)
            } perform: { _, count in count } expect: { _, _ in }
        }
    }

    @Test
    func rejectsMultipleFallbackRules() {
        #expect(throws: TestDesignError.self) {
            try verifyRules(Column("Books", values: [1, 2])) {
                Rule(1, action: 10)
                Otherwise(0)
                Otherwise(20)
            } perform: { $0 } expect: { _, _ in }
        }
    }

    @Test
    func requiresAnInputThatMatchesTheFallbackWhenInputsAreSupplied() throws {
        let table = DecisionTable(Condition("Available", isSatisfiedBy: { (available: Bool) in available })) {
            Rule(true, action: 10)
            Otherwise(0)
        }

        #expect(throws: TestDesignError.self) {
            try verifyRules(table, inputs: [true]) { $0 ? 10 : 0 } expect: { _, _ in }
        }

        var outcomes: [Int] = []
        try verifyRules(table, inputs: [true, false]) { $0 ? 10 : 0 } expect: { actual, expected in
            #expect(actual == expected)
            outcomes.append(expected)
        }
        #expect(outcomes == [10, 0])
    }

    @Test
    func skipsInfeasibleCombinationsAndAppliesTheFallbackToTheRest() throws {
        var inputs: [(Bool, Bool)] = []
        try verifyRules(Column("Wider than tall", values: [true, false]), Column("Taller than wide", values: [true, false])) {
            Otherwise(false)
            Rule(true, true, infeasibleBecause: "Width and height cannot each exceed the other.")
        } perform: { isWide, isTall in
            inputs.append((isWide, isTall))
            return isWide && isTall
        } expect: { actual, expected in
            #expect(actual == expected)
        }

        #expect(inputs.elementsEqual([(true, false), (false, true), (false, false)], by: ==))
    }

    @Test
    func reportsUndeclaredRuleValuesEvenWithAFallback() {
        #expect {
            try verifyRules(Column("Books", values: [1, 2])) {
                Rule(3, action: 30)
                Otherwise(0)
            } perform: { $0 } expect: { _, _ in }
        } throws: { error in
            guard let error = error as? TestDesignError else { return false }
            return ["Books", "3"].allSatisfy(error.description.contains)
        }
    }

    @Test(arguments: [[Int](), [1, 1]])
    func rejectsColumnsWithMissingOrDuplicateValues(_ values: [Int]) {
        #expect(throws: TestDesignError.self) {
            try verifyRules(Column("Books", values: values)) {
                Rule(.any, action: 0)
            } perform: { $0 } expect: { _, _ in }
        }
    }
}

private extension RuleTableTests {
    actor Readings {
        private(set) var centimeters: [Int] = []

        func record(_ value: Int) -> Int {
            centimeters.append(value)
            return value
        }
    }
}
