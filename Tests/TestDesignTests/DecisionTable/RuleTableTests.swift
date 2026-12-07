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
    func combinesLoopGeneratedRulesWithSurroundingRules() {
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
        #verifyRules(RuleTable(table, inputs: inputs) { order in
            if order.books == 1 { return order.member ? 10 : 0 }
            return order.member ? 20 : 30
        })
    }

    @Test
    func anEmptyLoopLeavesAnUncoveredCaseThatFailsBeforeExecution() {
        let table = DecisionTable(DecisionCondition("Books", values: [1, 2], evaluating: { (value: Int) in value })) {
            RuleRow(1, action: 10)
            for count in [Int]() {
                RuleRow(count, action: 20)
            }
        }
        var performed: [Int] = []
        let failures = verificationFailures {
            #verifyRules(RuleTable(table, inputs: [1, 2]) { count in
                performed.append(count)
                return count
            })
        }
        #expect(failures == ["Invalid decision table: No rule matches the combination (Books=2)."])
        #expect(performed.isEmpty)
    }

    @Test
    func passesMappedRepresentativeInputsToTheAsyncOperation() async {
        let readings = Readings()
        let columns = RuleColumns(RuleColumn("Length (m)", values: [1, 2, 3]) { $0 * 100 })
        let table = RuleTable(columns: columns) {
            for meters in 1...3 {
                RuleRow(meters, action: meters * 100)
            }
        } perform: { centimeters in
            await readings.record(centimeters)
        }
        await #verifyRules(table)
        #expect(await readings.centimeters == [100, 200, 300])
    }

    @Test
    func appliesExplicitAndFallbackRulesInColumnDeclarationOrder() {
        let columns = RuleColumns {
            RuleColumn("Member", yes: "has a card", no: "no card").allowingWildcard()
            RuleColumn("Books", values: [3, 1, 2])
        }
        var inputs: [(String, Int)] = []
        let table = RuleTable(columns: columns, rows: [.init(.any, 3, action: 30), .init(true, 1, action: 10), .otherwise(0)]) { membership, count in
            inputs.append((membership, count))
            if count == 3 { return 30 }
            return membership == "has a card" && count == 1 ? 10 : 0
        }
        #verifyRules(table)

        let expectedInputs = [
            ("has a card", 3), ("has a card", 1), ("has a card", 2),
            ("no card", 3), ("no card", 1), ("no card", 2)
        ]
        #expect(inputs.elementsEqual(expectedInputs, by: ==))
    }

    @Test
    func stringAndFloatingPointLiteralsMatchExactValuesAlongsideWildcards() {
        let editionNumber = 2
        let columns = RuleColumns {
            RuleColumn("Edition", values: ["Standard", "Edition 2"]).allowingWildcard()
            RuleColumn("Weight (kg)", values: [0.5, 1.5]).allowingWildcard()
            RuleColumn("Gift wrapped", values: [false, true]).allowingWildcard()
        }
        @RuleRowBuilder<Int, RuleMatch<String>, RuleMatch<Double>, RuleMatch<Bool>>
        var rules: [RuleRow<Int, RuleMatch<String>, RuleMatch<Double>, RuleMatch<Bool>>] {
            RuleRow("Standard", 0.5, .any, action: 1)
            RuleRow("Edition \(editionNumber)", .any, true, action: 2)
            RuleRow.otherwise(0)
        }
        let table = RuleTable(columns: columns, rows: rules) { edition, weight, wrapped in
            if edition == "Standard", weight == 0.5 { return 1 }
            return edition == "Edition 2" && wrapped ? 2 : 0
        }
        #verifyRules(table)
    }

    @Test
    func matchesCharacterUnicodeScalarAndFloatLiteralsByColumnType() {
        let columns = RuleColumns {
            RuleColumn("Suit", values: ["♥️", "♠️"] as [Character]).allowingWildcard()
            RuleColumn("Grade", values: ["A", "B"] as [Unicode.Scalar]).allowingWildcard()
            RuleColumn("Multiplier", values: [0.5, 1.5] as [Float]).allowingWildcard()
        }
        @RuleRowBuilder<Int, RuleMatch<Character>, RuleMatch<Unicode.Scalar>, RuleMatch<Float>>
        var rules: [RuleRow<Int, RuleMatch<Character>, RuleMatch<Unicode.Scalar>, RuleMatch<Float>>] {
            RuleRow("♥️", "A", .any, action: 1)
            RuleRow(.any, "B", 1.5, action: 2)
            RuleRow.otherwise(0)
        }
        let table = RuleTable(columns: columns, rows: rules) { suit, grade, multiplier in
            if suit == "♥️", grade == "A" { return 1 }
            return grade == "B" && multiplier == 1.5 ? 2 : 0
        }
        #verifyRules(table)
    }

    @Test
    func wildcardsMatchAllOptionalValuesAndExplicitNilMatchesOnlyNil() {
        let columns = RuleColumns {
            RuleColumn("Member", values: [true, false])
            RuleColumn("Books", values: [nil, 1]).allowingWildcard()
        }
        let table = RuleTable(columns: columns, rows: [
            .init(true, .any, action: 10), .init(false, .value(nil), action: 20), .otherwise(30)
        ]) { member, books in
            if member { return 10 }
            return books == nil ? 20 : 30
        }
        #verifyRules(table)
    }

    @Test
    func optionalConditionMatchesBareNilAlongsideAWildcardCondition() {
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
        #verifyRules(RuleTable(table, inputs: orders) { order in
            guard order.coupon != nil else { return 0 }
            return order.isMember ? 20 : 10
        })
    }

    @Test
    func singleOptionalColumnMatchesNilBeforeApplyingTheFallback() {
        let columns = RuleColumns(RuleColumn("Books", values: [nil, 1]))
        let table = RuleTable(columns: columns, rows: [.init(nil, action: 10), .otherwise(20)]) { books in
            books == nil ? 10 : 20
        }
        #verifyRules(table)
    }

    @Test
    func exactRuleMatchColumnTreatsAnyAsADomainValue() {
        let columns = RuleColumns(RuleColumn("Selection", values: [RuleMatch<Int>.any, .value(1)]))
        let table = RuleTable(columns: columns, rows: [.init(.any, action: true), .otherwise(false)]) { selection in
            selection == .any
        }
        #verifyRules(table)
    }

    @Test(arguments: [(nil, 7), (7, nil)] as [(Int?, Int?)])
    func singleColumnTablesAcceptNilForExplicitAndFallbackOutcomes(_ action: Int?, _ fallback: Int?) {
        let columns = RuleColumns(RuleColumn("Saved", values: [false, true]))
        #verifyRules(RuleTable(columns: columns, rows: [.init(true, action: action), .otherwise(fallback)]) { saved in
            saved ? action : fallback
        })
    }

    @Test
    func reportsTheUncoveredColumnNameAndValueWhenThereIsNoFallback() {
        let columns = RuleColumns {
            RuleColumn("Books", values: [1, 2])
            RuleColumn("Member", values: [true, false]).allowingWildcard()
        }
        var performed: [Int] = []
        let table = RuleTable(columns: columns, rows: [.init(1, .any, action: 10)]) { count, _ in
            performed.append(count)
            return count
        }
        let failures = verificationFailures { #verifyRules(table) }
        #expect(failures == ["Invalid decision table: No rule matches the combination (Books=2, Member=true)."])
        #expect(performed.isEmpty)
    }

    @Test
    func rejectsOverlappingExplicitRulesEvenWithAFallback() {
        let columns = RuleColumns {
            RuleColumn("Member", values: [true, false]).allowingWildcard()
            RuleColumn("Books", values: [1, 2])
        }
        var performed: [Int] = []
        let table = RuleTable(columns: columns, rows: [.init(.any, 1, action: 10), .init(true, 1, action: 20), .otherwise(0)]) { _, count in
            performed.append(count)
            return count
        }
        let failures = verificationFailures { #verifyRules(table) }
        #expect(failures == ["Invalid decision table: Multiple rules (R1, R2) match the combination (Member=true, Books=1)."])
        #expect(performed.isEmpty)
    }

    @Test
    func rejectsMultipleFallbackRules() {
        let columns = RuleColumns(RuleColumn("Books", values: [1, 2]))
        let table = RuleTable(columns: columns, rows: [.init(1, action: 10), .otherwise(0), .otherwise(20)]) { $0 }
        let failures = verificationFailures { #verifyRules(table) }
        #expect(failures == ["Invalid decision table: The table declares more than one fallback rule."])
    }

    @Test
    func requiresAnInputThatMatchesTheFallbackWhenInputsAreSupplied() {
        let table = DecisionTable(DecisionCondition("Available", isSatisfiedBy: { (available: Bool) in available })) {
            RuleRow(true, action: 10)
            RuleRow.otherwise(0)
        }
        let failures = verificationFailures { #verifyRules(RuleTable(table, inputs: [true]) { $0 ? 10 : 0 }) }
        #expect(failures == ["Invalid decision table: No test input matches rule R2 (Available=any)."])
        #verifyRules(RuleTable(table, inputs: [true, false]) { $0 ? 10 : 0 })
    }

    @Test
    func skipsInfeasibleCombinationsAndAppliesTheFallbackToTheRest() {
        let columns = RuleColumns(RuleColumn("Wider than tall", values: [true, false]), RuleColumn("Taller than wide", values: [true, false]))
        var inputs: [(Bool, Bool)] = []
        let table = RuleTable(columns: columns, rows: [
            .otherwise(false), .init(true, true, infeasibleBecause: "Width and height cannot each exceed the other.")
        ]) { isWide, isTall in
            inputs.append((isWide, isTall))
            return isWide && isTall
        }
        #verifyRules(table)
        #expect(inputs.elementsEqual([(true, false), (false, true), (false, false)], by: ==))
    }

    @Test
    func reportsUndeclaredRuleValuesEvenWithAFallback() {
        let columns = RuleColumns(RuleColumn("Books", values: [1, 2]))
        let table = RuleTable(columns: columns, rows: [.init(3, action: 30), .otherwise(0)]) { $0 }
        let failures = verificationFailures { #verifyRules(table) }
        #expect(failures == ["Invalid decision table: Rule R1 uses the undeclared value 3 for condition 'Books'."])
    }

    @Test(arguments: [([Int](), "must declare at least one value"), ([1, 1], "declares the value 1 more than once")])
    func rejectsColumnsWithMissingOrDuplicateValues(_ values: [Int], _ reason: String) {
        let columns = RuleColumns(RuleColumn("Books", values: values).allowingWildcard())
        let table = RuleTable(columns: columns, rows: [.init(.any, action: 0)]) { $0 }
        let failures = verificationFailures { #verifyRules(table) }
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
