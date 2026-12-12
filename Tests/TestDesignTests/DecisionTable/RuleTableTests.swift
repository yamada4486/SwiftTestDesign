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
    func validatesComposedRuleDeclarationsWithoutRunningTheOperation() throws {
        struct Counts: RuleTable {
            var columns: some RuleColumns { RuleColumn("Count", values: [1, 2, 3]) }

            @RuleTableRowBuilder<Self>
            var positiveCounts: some RuleRows {
                let counts = [0, 1, 2].map { RuleRow(values: $0, action: $0) }
                counts.dropFirst()
            }

            var rows: some RuleRows {
                positiveCounts
                RuleRow(values: 3, action: 3)
            }

            func perform(_ count: Int) -> Int {
                Issue.record("Validation reached the operation.")
                return count
            }
        }

        try Counts().validate()
    }

    @Test
    func combinesLoopGeneratedRulesWithSurroundingRules() async {
        struct Orders: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Books", values: [1, 2, 3])
            }

            var rows: some RuleRows {
                RuleRow(values: true, 1, action: 10)
                for count in [2, 3] {
                    RuleRow(values: true, count, action: 20)
                    RuleRow(values: false, count, action: 30)
                }
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Bool, Int)) -> Int {
                let (member, books) = input
                if books == 1 { return member ? 10 : 0 }
                return member ? 20 : 30
            }
        }

        await #verifyRules(Orders())
    }

    @Test
    func anEmptyLoopLeavesAnUncoveredCaseThatFailsBeforeExecution() async {
        struct Books: RuleTable {
            var columns: some RuleColumns { RuleColumn("Books", values: [1, 2]) }

            var rows: some RuleRows {
                RuleRow(values: 1, action: 10)
                for count in [Int]() {
                    RuleRow(values: count, action: 20)
                }
            }

            func perform(_ count: Int) -> Int {
                Issue.record("An uncovered table reached the operation.")
                return count
            }
        }

        let failures = await verificationFailures { await #verifyRules(Books()) }
        #expect(failures == ["Invalid decision table: No rule matches the combination (Books=2)."])
    }

    @Test
    func passesMappedRepresentativeInputsToTheAsyncOperation() async {
        struct Lengths: RuleTable {
            let readings = Readings()

            var columns: some RuleColumns {
                RuleColumn("Length (m)", values: [1, 2, 3]) { $0 * 100 }
            }

            var rows: some RuleRows {
                for meters in 1...3 {
                    RuleRow(values: meters, action: meters * 100)
                }
            }

            func perform(_ centimeters: Int) async -> Int {
                await readings.record(centimeters)
            }
        }

        let table = Lengths()
        await #verifyRules(table)
        #expect(await table.readings.centimeters == [100, 200, 300])
    }

    @Test
    func appliesExplicitAndFallbackRulesInColumnDeclarationOrder() async {
        final class Orders: RuleTable {
            typealias Fields = (Bool, Int)

            var inputs: [(String, Int)] = []

            var columns: some RuleColumns {
                RuleColumn("Member", yes: "has a card", no: "no card")
                RuleColumn("Books", values: [3, 1, 2])
            }

            var rows: some RuleRows {
                RuleRow(valuesMatching: .any, .value(3), action: 30)
                RuleRow(values: true, 1, action: 10)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (String, Int)) -> Int {
                inputs.append(input)
                let (membership, count) = input
                if count == 3 { return 30 }
                return membership == "has a card" && count == 1 ? 10 : 0
            }
        }

        let table = Orders()
        await #verifyRules(table)
        let expectedInputs = [
            ("has a card", 3), ("has a card", 1), ("has a card", 2),
            ("no card", 3), ("no card", 1), ("no card", 2)
        ]
        #expect(table.inputs.elementsEqual(expectedInputs, by: ==))
    }

    @Test
    func stringAndFloatingPointLiteralsMatchExactValuesAlongsideWildcards() async {
        struct Editions: RuleTable {
            let editionNumber = 2

            var columns: some RuleColumns {
                RuleColumn("Edition", values: ["Standard", "Edition 2"])
                RuleColumn("Weight (kg)", values: [0.5, 1.5])
                RuleColumn("Gift wrapped", values: [false, true])
            }

            var rows: some RuleRows {
                let standard: RuleMatch<String> = "Standard"
                let light: RuleMatch<Double> = 0.5
                let edition: RuleMatch<String> = "Edition \(editionNumber)"
                let wrapped: RuleMatch<Bool> = true
                RuleRow(valuesMatching: standard, light, .any, action: 1)
                RuleRow(valuesMatching: edition, .any, wrapped, action: 2)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (String, Double, Bool)) -> Int {
                let (edition, weight, wrapped) = input
                if edition == "Standard", weight == 0.5 { return 1 }
                return edition == "Edition 2" && wrapped ? 2 : 0
            }
        }

        await #verifyRules(Editions())
    }

    @Test
    func matchesCharacterUnicodeScalarAndFloatLiteralsByColumnType() async {
        struct Cards: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Suit", values: ["♥️", "♠️"] as [Character])
                RuleColumn("Grade", values: ["A", "B"] as [Unicode.Scalar])
                RuleColumn("Multiplier", values: [0.5, 1.5] as [Float])
            }

            var rows: some RuleRows {
                let hearts: RuleMatch<Character> = "♥️"
                let gradeA: RuleMatch<Unicode.Scalar> = "A"
                let gradeB: RuleMatch<Unicode.Scalar> = "B"
                let multiplier: RuleMatch<Float> = 1.5
                RuleRow(valuesMatching: hearts, gradeA, .any, action: 1)
                RuleRow(valuesMatching: .any, gradeB, multiplier, action: 2)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Character, Unicode.Scalar, Float)) -> Int {
                let (suit, grade, multiplier) = input
                if suit == "♥️", grade == "A" { return 1 }
                return grade == "B" && multiplier == 1.5 ? 2 : 0
            }
        }

        await #verifyRules(Cards())
    }

    @Test
    func wildcardsMatchAllOptionalValuesAndExplicitNilMatchesOnlyNil() async {
        struct Orders: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Books", values: [nil, 1])
            }

            var rows: some RuleRows {
                RuleRow(valuesMatching: .value(true), .any, action: 10)
                RuleRow(valuesMatching: .value(false), .value(nil), action: 20)
                RuleRow.otherwise(30)
            }

            func perform(_ input: (Bool, Int?)) -> Int {
                let (member, books) = input
                if member { return 10 }
                return books == nil ? 20 : 30
            }
        }

        await #verifyRules(Orders())
    }

    @Test
    func singleOptionalColumnMatchesNilBeforeApplyingTheFallback() async {
        struct Books: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Books", values: [nil, 1])
            }

            var rows: some RuleRows {
                RuleRow(values: nil, action: 10)
                RuleRow.otherwise(20)
            }

            func perform(_ books: Int?) -> Int { books == nil ? 10 : 20 }
        }

        await #verifyRules(Books())
    }

    @Test
    func singleColumnWildcardMatchesEveryValueBeforeApplyingTheFallback() async {
        final class Books: RuleTable {
            var inputs: [Int?] = []

            var columns: some RuleColumns {
                RuleColumn("Books", values: [nil, 1])
            }

            var rows: some RuleRows {
                RuleRow.otherwise(0)
                RuleRow(valuesMatching: .any, action: 10)
            }

            func perform(_ books: Int?) -> Int {
                inputs.append(books)
                return 10
            }
        }

        let table = Books()
        await #verifyRules(table)
        #expect(table.inputs == [nil, 1])
    }

    @Test
    func exactRuleMatchColumnTreatsAnyAsADomainValue() async {
        struct Selections: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Selection", values: [RuleMatch<Int>.any, .value(1)])
            }

            var rows: some RuleRows {
                RuleRow(values: .any, action: true)
                RuleRow.otherwise(false)
            }

            func perform(_ selection: RuleMatch<Int>) -> Bool { selection == .any }
        }

        await #verifyRules(Selections())
    }

    @Test(arguments: [(nil, 7), (7, nil)] as [(Int?, Int?)])
    func singleColumnTablesAcceptNilForExplicitAndFallbackOutcomes(_ action: Int?, _ fallback: Int?) async {
        struct SavedItems: RuleTable {
            let action: Int?
            let fallback: Int?

            var columns: some RuleColumns {
                RuleColumn("Saved", values: [false, true])
            }

            var rows: some RuleRows {
                RuleRow(values: true, action: action)
                RuleRow.otherwise(fallback)
            }

            func perform(_ saved: Bool) -> Int? { saved ? action : fallback }
        }

        await #verifyRules(SavedItems(action: action, fallback: fallback))
    }

    @Test
    func reportsTheUncoveredColumnNameAndValueWhenThereIsNoFallback() async {
        struct Orders: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Books", values: [1, 2])
                RuleColumn("Member", values: [true, false])
            }

            var rows: some RuleRows {
                RuleRow(valuesMatching: .value(1), .any, action: 10)
            }

            func perform(_ input: (Int, Bool)) -> Int {
                Issue.record("Invalid rules reached the operation.")
                return 0
            }
        }

        let table = Orders()
        let message = "No rule matches the combination (Books=2, Member=true)."
        #expect(throws: TestDesignError(message)) { try table.validate() }
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: \(message)"])
    }

    @Test
    func rejectsOverlappingExplicitRulesEvenWithAFallback() async {
        struct Orders: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Books", values: [1, 2])
            }

            var rows: some RuleRows {
                RuleRow(valuesMatching: .any, .value(1), action: 10)
                RuleRow(values: true, 1, action: 20)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Bool, Int)) -> Int {
                Issue.record("Invalid rules reached the operation.")
                return 0
            }
        }

        let table = Orders()
        let message = "Multiple rules (R1, R2) match the combination (Member=true, Books=1)."
        #expect(throws: TestDesignError(message)) { try table.validate() }
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: \(message)"])
    }

    @Test
    func rejectsMultipleFallbackRules() async {
        struct Books: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Books", values: [1, 2])
            }

            var rows: some RuleRows {
                RuleRow(values: 1, action: 10)
                RuleRow.otherwise(0)
                RuleRow.otherwise(20)
            }

            func perform(_ books: Int) -> Int { books }
        }

        let table = Books()
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: The table declares more than one fallback rule."])
    }

    @Test
    func skipsInfeasibleCombinationsAndAppliesTheFallbackToTheRest() async {
        final class Dimensions: RuleTable {
            var inputs: [(Bool, Bool)] = []

            var columns: some RuleColumns {
                RuleColumn("Wider than tall", values: [true, false])
                RuleColumn("Taller than wide", values: [true, false])
            }

            var rows: some RuleRows {
                RuleRow.otherwise(false)
                RuleRow(values: true, true, infeasibleBecause: "Width and height cannot each exceed the other.")
            }

            func perform(_ input: (Bool, Bool)) -> Bool {
                inputs.append(input)
                let (isWide, isTall) = input
                return isWide && isTall
            }
        }

        let table = Dimensions()
        await #verifyRules(table)
        #expect(table.inputs.elementsEqual([(true, false), (false, true), (false, false)], by: ==))
    }

    @Test
    func reportsUndeclaredRuleValuesEvenWithAFallback() async {
        struct Books: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Books", values: [1, 2])
            }

            var rows: some RuleRows {
                RuleRow(values: 3, action: 30)
                RuleRow.otherwise(0)
            }

            func perform(_ books: Int) -> Int { books }
        }

        let table = Books()
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: Rule R1 uses the undeclared value 3 for condition 'Books'."])
    }

    @Test(arguments: [([Int](), "must declare at least one value"), ([1, 1], "declares the value 1 more than once")])
    func rejectsColumnsWithMissingOrDuplicateValues(_ values: [Int], _ reason: String) async {
        struct Books: RuleTable {
            let values: [Int]

            var columns: some RuleColumns {
                RuleColumn("Books", values: values)
            }

            var rows: some RuleRows {
                RuleRow(valuesMatching: .any, action: 0)
            }

            func perform(_ books: Int) -> Int { books }
        }

        let table = Books(values: values)
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: Condition 'Books' \(reason)."])
    }

    private actor Readings {
        private(set) var centimeters: [Int] = []

        func record(_ value: Int) -> Int {
            centimeters.append(value)
            return value
        }
    }
}
