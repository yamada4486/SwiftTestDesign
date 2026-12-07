//
//  VerifyRulesTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct VerifyRulesTests {
    @Test
    func externalColumnsReuseRepresentativeInputsWithDifferentRules() async {
        let text = RuleColumn("Has text", yes: "Hi", no: "")
        let limit = RuleColumn("Character limit", values: [1, 2])
        var inputs: [(String, Int)] = []
        let fits = TextLimits(text: text, limit: limit, rules: [
            .init(true, 1, action: false), .otherwise(true)
        ]) { text, limit in
            inputs.append((text, limit))
            return text.count <= limit
        }

        await #verifyRules(fits)
        #expect(inputs.elementsEqual([("Hi", 1), ("Hi", 2), ("", 1), ("", 2)], by: ==))

        var lengths: [Int] = []
        let truncated = TextLimits(text: text, limit: limit, rules: [
            .init(true, 1, action: 1), .init(true, 2, action: 2), .otherwise(0)
        ]) { text, limit in
            let length = min(text.count, limit)
            lengths.append(length)
            return length
        }

        await #verifyRules(truncated)
        #expect(lengths == [1, 2, 0, 0])
    }

    private struct TextLimits<Result: Equatable & Sendable>: RuleTable {
        typealias Fields = (Bool, Int)

        let text: RuleColumn<Bool, String>
        let limit: RuleColumn<Int, Int>
        let rules: [RuleRow<Result, Bool, Int>]
        let evaluate: (String, Int) -> Result

        var columns: some RuleColumns {
            text
            limit
        }

        var rows: some RuleRows { rules }

        func perform(_ input: (String, Int)) -> Result {
            evaluate(input.0, input.1)
        }
    }

    @Test
    func overlappingRulesFailBeforeRunningAnAsyncOperation() async {
        struct Books: RuleTable {
            typealias Fields = Bool

            var columns: some RuleColumns { RuleColumn("Books", yes: 2, no: 0) }

            var rows: some RuleRows {
                RuleRow(true, action: true)
                RuleRow(true, action: false)
                RuleRow.otherwise(false)
            }

            func perform(_ count: Int) async -> Bool {
                await Task.yield()
                Issue.record("Overlapping rules reached the operation.")
                return count > 0
            }
        }

        let failures = await verificationFailures { await #verifyRules(Books()) }
        #expect(failures == ["Invalid decision table: Multiple rules (R1, R2) match the combination (Books=true)."])
    }

    @Test
    func verifiesEachInputPropertyAgainstItsExpectedOutcomeInOrder() async {
        let table = DecisionTable(
            DecisionCondition("Character count", values: [0, 1, 2], evaluating: \String.count)
        ) {
            RuleRow(0, action: true)
            RuleRow.otherwise(false)
        }
        let inputs = ["AB", "", "A", "B"]
        var verified: [String] = []
        await #verifyRules(table, inputs: inputs, perform: { text in
            verified.append(text)
            return text.isEmpty
        })
        #expect(verified == inputs)
    }

    @Test
    func checksANonEquatableOutcomeBeforePerformingTheNextOperation() async {
        struct Expected: Sendable {
            let minimum: Int
        }

        final class Counts: RuleTable {
            var calls: [String] = []

            var columns: some RuleColumns { RuleColumn("Count", values: [1, 2]) }
            var rows: some RuleRows { RuleRow.otherwise(Expected(minimum: 1)) }

            func perform(_ count: Int) -> Int {
                calls.append("perform \(count)")
                return count
            }

            func expect(_ count: Int, _ expected: Expected) -> Bool {
                calls.append("check \(count)")
                return count >= expected.minimum
            }
        }

        let table = Counts()
        await #verifyRules(table)
        #expect(table.calls == ["perform 1", "check 1", "perform 2", "check 2"])
    }

    @Test
    @MainActor
    func awaitsAnAsyncComparisonForASynchronousOperation() async {
        @MainActor final class Counts: RuleTable {
            var compared: [Int] = []

            nonisolated var columns: some RuleColumns { RuleColumn("Count", values: [1, 2]) }
            nonisolated var rows: some RuleRows {
                RuleRow(1, action: 2)
                RuleRow.otherwise(4)
            }

            nonisolated func perform(_ count: Int) -> Int { count * 2 }

            @MainActor
            func expect(_ actual: Int, _ expected: Int) async -> Bool {
                await Task.yield()
                compared.append(actual)
                return actual == expected
            }
        }

        let table = Counts()
        await #verifyRules(table)
        #expect(table.compared == [2, 4])
    }

    @Test
    @MainActor
    func asyncChecksRunOnTheCallingActorAndContinueAfterErrors() async {
        enum Failure: Error { case operation, verification }

        final class Books: RuleTable {
            var calls: [String] = []

            var columns: some RuleColumns { RuleColumn("Books", values: [1, 2, 3]) }
            var rows: some RuleRows { RuleRow.otherwise(3) }

            func perform(_ count: Int) async throws -> Int {
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("perform \(count)")
                if count == 1 { throw Failure.operation }
                return count
            }

            func expect(_ actual: Int, _ expected: Int) async throws -> Bool {
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("check \(actual)")
                if actual == 2 { throw Failure.verification }
                return actual == expected
            }
        }

        let table = Books()
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures.count == 2)
        #expect(failures.first?.contains("operation threw operation") == true)
        #expect(failures.last?.contains("actual 2, comparison threw verification") == true)
        #expect(table.calls == ["perform 1", "perform 2", "check 2", "perform 3", "check 3"])
    }
}
