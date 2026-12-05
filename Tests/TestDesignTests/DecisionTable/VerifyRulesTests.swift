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
    func externalColumnsReuseRepresentativeInputsWithDifferentRules() {
        let columns = RuleColumns {
            RuleColumn("Has text", yes: "Hi", no: "")
            RuleColumn("Character limit", values: [1, 2])
        }
        var inputs: [(String, Int)] = []
        let rules: [RuleRow<Bool, Bool, Int>] = [.init(true, 1, action: false), .otherwise(true)]
        #verifyRules(RuleTable(columns: columns, rows: rules) { text, limit in
            inputs.append((text, limit))
            return text.count <= limit
        })
        #expect(inputs.elementsEqual([("Hi", 1), ("Hi", 2), ("", 1), ("", 2)], by: ==))

        var lengths: [Int] = []
        #verifyRules(RuleTable(columns: columns, rows: [.init(true, 1, action: 1), .init(true, 2, action: 2), .otherwise(0)]) { text, limit in
            let length = min(text.count, limit)
            lengths.append(length)
            return length
        })
        #expect(lengths == [1, 2, 0, 0])
    }

    @Test
    @MainActor
    func overlappingRulesFailBeforeRunningAnAsyncOperation() async {
        let columns = RuleColumns(RuleColumn("Books", yes: 2, no: 0))
        var calls: [Int] = []
        let table = RuleTable(columns: columns, rows: [.init(true, action: true), .init(true, action: false), .otherwise(false)]) { count in
            await Task.yield()
            calls.append(count)
            return count > 0
        }
        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures == ["Invalid decision table: Multiple rules (R1, R2) match the combination (Books=true)."])
        #expect(calls.isEmpty)
    }

    @Test
    func verifiesEachInputPropertyAgainstItsExpectedOutcomeInOrder() {
        let table = DecisionTable(
            DecisionCondition("Character count", values: [0, 1, 2], evaluating: \String.count)
        ) {
            RuleRow(0, action: true)
            RuleRow.otherwise(false)
        }
        let inputs = ["AB", "", "A", "B"]
        var verified: [String] = []
        #verifyRules(RuleTable(table, inputs: inputs) { text in
            verified.append(text)
            return text.isEmpty
        })
        #expect(verified == inputs)
    }

    @Test
    func checksANonEquatableOutcomeBeforePerformingTheNextOperation() {
        struct Expected: Sendable {
            let minimum: Int
        }

        let columns = RuleColumns(RuleColumn("Count", values: [1, 2]))
        var calls: [String] = []
        let table = RuleTable(columns: columns, rows: [.otherwise(Expected(minimum: 1))]) { count in
            calls.append("perform \(count)")
            return count
        } expect: { count, expected in
            calls.append("check \(count)")
            return count >= expected.minimum
        }

        #verifyRules(table)
        #expect(calls == ["perform 1", "check 1", "perform 2", "check 2"])
    }

    @Test
    @MainActor
    func awaitsAnAsyncComparisonForASynchronousOperation() async {
        let columns = RuleColumns(RuleColumn("Count", values: [1, 2]))
        let double: (Int) -> Int = { $0 * 2 }
        var compared: [Int] = []
        let table = RuleTable(
            columns: columns,
            rows: [.init(1, action: 2), .otherwise(4)],
            perform: double
        ) { actual, expected in
            await Task.yield()
            compared.append(actual)
            return actual == expected
        }

        await #verifyRules(table)
        #expect(compared == [2, 4])
    }

    @Test
    @MainActor
    func asyncChecksRunOnTheCallingActorAndContinueAfterErrors() async {
        enum Failure: Error { case operation, verification }

        let columns = RuleColumns(RuleColumn("Books", values: [1, 2, 3]))
        var calls: [String] = []
        let table = RuleTable(columns: columns, rows: [.otherwise(3)]) { count in
            await Task.yield()
            MainActor.preconditionIsolated()
            calls.append("perform \(count)")
            if count == 1 { throw Failure.operation }
            return count
        } expect: { actual, expected in
            await Task.yield()
            MainActor.preconditionIsolated()
            calls.append("check \(actual)")
            if actual == 2 { throw Failure.verification }
            return actual == expected
        }

        let failures = await verificationFailures { await #verifyRules(table) }
        #expect(failures.count == 2)
        #expect(failures.first?.contains("operation threw operation") == true)
        #expect(failures.last?.contains("actual 2, comparison threw verification") == true)
        #expect(calls == ["perform 1", "perform 2", "check 2", "perform 3", "check 3"])
    }
}
