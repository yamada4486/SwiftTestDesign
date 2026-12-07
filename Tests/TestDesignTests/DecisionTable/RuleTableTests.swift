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
    func combinesLoopGeneratedRulesWithSurroundingRules() async {
        struct Order: Hashable {
            let member: Bool
            let books: Int
        }
        let table = DecisionTable(
            DecisionCondition("Member", \Order.member),
            DecisionCondition("Books", values: [1, 2, 3], evaluating: \Order.books)
        ) {
            RuleRow(true, 1, action: 10)
            for count in [2, 3] {
                RuleRow(true, count, action: 20)
                RuleRow(false, count, action: 30)
            }
            RuleRow.otherwise(0)
        }
        let inputs = [true, false].flatMap { member in (1...3).map { Order(member: member, books: $0) } }
        await #verifyRules(table, inputs: inputs, perform: { order in
            if order.books == 1 { return order.member ? 10 : 0 }
            return order.member ? 20 : 30
        })
    }

    @Test
    func anEmptyLoopLeavesAnUncoveredCaseThatFailsBeforeExecution() async {
        let table = DecisionTable(DecisionCondition("Books", values: [1, 2], evaluating: { (value: Int) in value })) {
            RuleRow(1, action: 10)
            for count in [Int]() {
                RuleRow(count, action: 20)
            }
        }
        var performed: [Int] = []
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [1, 2], perform: { count in
                performed.append(count)
                return count
            })
        }
        #expect(failures == ["Invalid decision table: No rule matches the combination (Books=2)."])
        #expect(performed.isEmpty)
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
                    RuleRow(meters, action: meters * 100)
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
            typealias Fields = (RuleMatch<Bool>, Int)

            var inputs: [(String, Int)] = []

            var columns: some RuleColumns {
                RuleColumn("Member", yes: "has a card", no: "no card").allowingWildcard()
                RuleColumn("Books", values: [3, 1, 2])
            }

            var rows: some RuleRows {
                RuleRow(.any, 3, action: 30)
                RuleRow(true, 1, action: 10)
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
            typealias Fields = (RuleMatch<String>, RuleMatch<Double>, RuleMatch<Bool>)

            let editionNumber = 2

            var columns: some RuleColumns {
                RuleColumn("Edition", values: ["Standard", "Edition 2"]).allowingWildcard()
                RuleColumn("Weight (kg)", values: [0.5, 1.5]).allowingWildcard()
                RuleColumn("Gift wrapped", values: [false, true]).allowingWildcard()
            }

            var rows: some RuleRows {
                RuleRow("Standard", 0.5, .any, action: 1)
                RuleRow("Edition \(editionNumber)", .any, true, action: 2)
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
            typealias Fields = (RuleMatch<Character>, RuleMatch<Unicode.Scalar>, RuleMatch<Float>)

            var columns: some RuleColumns {
                RuleColumn("Suit", values: ["♥️", "♠️"] as [Character]).allowingWildcard()
                RuleColumn("Grade", values: ["A", "B"] as [Unicode.Scalar]).allowingWildcard()
                RuleColumn("Multiplier", values: [0.5, 1.5] as [Float]).allowingWildcard()
            }

            var rows: some RuleRows {
                RuleRow("♥️", "A", .any, action: 1)
                RuleRow(.any, "B", 1.5, action: 2)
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
            typealias Fields = (Bool, RuleMatch<Int?>)

            var columns: some RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Books", values: [nil, 1]).allowingWildcard()
            }

            var rows: some RuleRows {
                RuleRow(true, .any, action: 10)
                RuleRow(false, .value(nil), action: 20)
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
    func optionalConditionMatchesBareNilAlongsideAWildcardCondition() async {
        struct Order: Hashable {
            let coupon: Int?
            let isMember: Bool
        }

        let table = DecisionTable(
            DecisionCondition("Coupon", values: [nil, 1], evaluating: \Order.coupon),
            DecisionCondition("Member", \Order.isMember).allowingWildcard()
        ) {
            RuleRow(nil, .any, action: 0)
            RuleRow(1, true, action: 20)
            RuleRow.otherwise(10)
        }
        let orders = [nil, 1].flatMap { coupon in
            [false, true].map { Order(coupon: coupon, isMember: $0) }
        }
        await #verifyRules(table, inputs: orders, perform: { order in
            guard order.coupon != nil else { return 0 }
            return order.isMember ? 20 : 10
        })
    }

    @Test
    func singleOptionalColumnMatchesNilBeforeApplyingTheFallback() async {
        struct Books: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Books", values: [nil, 1])
            }

            var rows: some RuleRows {
                RuleRow(nil, action: 10)
                RuleRow.otherwise(20)
            }

            func perform(_ books: Int?) -> Int { books == nil ? 10 : 20 }
        }

        await #verifyRules(Books())
    }

    @Test
    func exactRuleMatchColumnTreatsAnyAsADomainValue() async {
        struct Selections: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Selection", values: [RuleMatch<Int>.any, .value(1)])
            }

            var rows: some RuleRows {
                RuleRow(.any, action: true)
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
                RuleRow(true, action: action)
                RuleRow.otherwise(fallback)
            }

            func perform(_ saved: Bool) -> Int? { saved ? action : fallback }
        }

        await #verifyRules(SavedItems(action: action, fallback: fallback))
    }

    @Test
    func reportsTheUncoveredColumnNameAndValueWhenThereIsNoFallback() async {
        struct Orders: RuleTable {
            typealias Fields = (Int, RuleMatch<Bool>)

            var columns: some RuleColumns {
                RuleColumn("Books", values: [1, 2])
                RuleColumn("Member", values: [true, false]).allowingWildcard()
            }

            var rows: some RuleRows {
                RuleRow(1, .any, action: 10)
            }

            func perform(_ input: (Int, Bool)) -> Int {
                Issue.record("Invalid rules reached the operation.")
                return 0
            }
        }

        let table = Orders()
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: No rule matches the combination (Books=2, Member=true)."])
    }

    @Test
    func rejectsOverlappingExplicitRulesEvenWithAFallback() async {
        struct Orders: RuleTable {
            typealias Fields = (RuleMatch<Bool>, Int)

            var columns: some RuleColumns {
                RuleColumn("Member", values: [true, false]).allowingWildcard()
                RuleColumn("Books", values: [1, 2])
            }

            var rows: some RuleRows {
                RuleRow(.any, 1, action: 10)
                RuleRow(true, 1, action: 20)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Bool, Int)) -> Int {
                Issue.record("Invalid rules reached the operation.")
                return 0
            }
        }

        let table = Orders()
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: Multiple rules (R1, R2) match the combination (Member=true, Books=1)."])
    }

    @Test
    func rejectsMultipleFallbackRules() async {
        struct Books: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Books", values: [1, 2])
            }

            var rows: some RuleRows {
                RuleRow(1, action: 10)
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
    func requiresAnInputThatMatchesTheFallbackWhenInputsAreSupplied() async {
        let table = DecisionTable(DecisionCondition("Available", isSatisfiedBy: { (available: Bool) in available })) {
            RuleRow(true, action: 10)
            RuleRow.otherwise(0)
        }
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [true], perform: { $0 ? 10 : 0 })
        }
        #expect(failures == ["Invalid decision table: No test input matches rule R2 (Available=any)."])
        await #verifyRules(table, inputs: [true, false], perform: { $0 ? 10 : 0 })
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
                RuleRow(true, true, infeasibleBecause: "Width and height cannot each exceed the other.")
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
                RuleRow(3, action: 30)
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
            typealias Fields = RuleMatch<Int>

            let values: [Int]

            var columns: some RuleColumns {
                RuleColumn("Books", values: values).allowingWildcard()
            }

            var rows: some RuleRows {
                RuleRow(.any, action: 0)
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
