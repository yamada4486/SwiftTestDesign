//
//  RuleTableVerificationTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import TestDesign
import Testing

struct RuleTableVerificationTests {
    @Test
    func comparesTheComputedPropertyOfEachOrderWithItsMatchingRow() async {
        struct Order {
            let isMember: Bool
            let subtotal: Int

            var shippingFee: Int { isMember || subtotal >= 30 ? 0 : 5 }
        }

        struct ShippingFees: RuleTable {
            typealias Fields = (Bool, Bool)

            var columns: some RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Meets threshold", yes: 30, no: 29)
            }

            var rows: some RuleRows {
                RuleRow(true, true, action: 1)
                RuleRow(false, false, action: 4)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Bool, Int)) -> Int {
                let (member, subtotal) = input
                return Order(isMember: member, subtotal: subtotal).shippingFee
            }
        }

        let failures = await verificationFailures { await #verifyRules(ShippingFees()) }
        #expect(failures == [
            "R1 (Member=true, Meets threshold=true), inputs (true, 30): expected 1, actual 0.",
            "R2 (Member=false, Meets threshold=false), inputs (false, 29): expected 4, actual 5."
        ])
    }

    @Test
    func comparesTheProjectedAsyncResultAfterAnOperationThrows() async throws {
        struct Lengths: RuleTable {
            typealias Fields = [RuleMatch<Int>]

            var columns: some RuleColumns {
                [RuleColumn("Length", values: [1, 2, 3])]
            }

            var rows: some RuleRows { RuleArrayRow.otherwise(3) }

            func perform(_ inputs: [Int]) async throws -> Int {
                await Task.yield()
                if inputs == [1] { throw SampleError.unavailable }
                return String(repeating: "x", count: inputs[0]).count
            }
        }

        let failures = await verificationFailures { await #verifyRules(Lengths()) }
        try #require(failures.count == 2)
        #expect(failures[0].contains("operation threw unavailable"))
        #expect(failures[1].contains("inputs [2]: expected 3, actual 2."))
    }

    @Test
    func reportsEveryCaseWithItsRuleInputsAndOutcomeAfterAMismatchOrThrow() async throws {
        struct Counts: RuleTable {
            var columns: some RuleColumns {
                RuleColumn("Count", values: [1, 2, 3]) { $0 * 10 }
                RuleColumn("Active", values: [true])
            }

            var rows: some RuleRows {
                RuleRow(3, true, action: 30)
                RuleRow.otherwise(0)
            }

            func perform(_ input: (Int, Bool)) throws -> Int {
                let (count, _) = input
                if count == 20 { throw SampleError.unavailable }
                return count
            }
        }

        let failures = await verificationFailures { await #verifyRules(Counts()) }
        try #require(failures.count == 2)
        #expect(failures[0].contains("R2 (Count=1, Active=true)"))
        #expect(failures[0].contains("(10, true): expected 0, actual 10"))
        #expect(failures[1].contains("operation threw unavailable"))
    }

    @Test
    func suppliedColumnArrayPreservesInputOrderAndRejectsIncorrectRuleWidthsBeforeExecution() async {
        final class Counts: RuleTable {
            typealias Fields = [RuleMatch<Bool>]

            let countRules: [RuleArrayRow<Bool, Int>]
            var visited: [[Int]] = []

            init(_ countRules: [RuleArrayRow<Bool, Int>]) {
                self.countRules = countRules
            }

            var columns: some RuleColumns {
                ["First", "Second"].map { RuleColumn($0, yes: 1, no: 0) }
            }

            var rows: some RuleRows { countRules }

            func perform(_ inputs: [Int]) -> Int {
                visited.append(inputs)
                return inputs[0]
            }
        }

        let valid = Counts([RuleRow([true, .any], action: 1), .otherwise(0)])
        await #verifyRules(valid)
        #expect(valid.visited == [[1, 1], [1, 0], [0, 1], [0, 0]])

        let wrongWidths: [[RuleMatch<Bool>]] = [[], [true]]
        for matches in wrongWidths {
            let invalid = Counts([.init(matches, action: 1)])
            let failures = await verificationFailures { await #verifyRules(invalid) }
            #expect(invalid.visited.isEmpty)
            #expect(failures == ["Invalid decision table: Rule R1 requires one entry per column (expected 2, found \(matches.count))."])
        }
    }

    @Test
    @MainActor
    func asyncClassifiedInputsRunOnTheOperationActorAndContinueAfterFailure() async throws {
        let condition = DecisionCondition("Even", isSatisfiedBy: { (value: Int) in value.isMultiple(of: 2) })
        let table = DecisionTable(condition) {
            RuleRow(true, action: true)
            RuleRow.otherwise(false)
        }
        var calls: [Int] = []
        let failures = await verificationFailures {
            await #verifyRules(table, inputs: [3, 1, 2], perform: { value in
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append(value)
                return value == 1
            })
        }
        #expect(calls == [3, 1, 2])
        try #require(failures.count == 2)
        #expect(failures[0].contains("R2 (Even=false), inputs 1"))
        #expect(failures[1].contains("R1 (Even=true), inputs 2"))
    }

    private enum SampleError: Error {
        case unavailable
    }
}
