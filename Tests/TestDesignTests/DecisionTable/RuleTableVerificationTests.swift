import TestDesign
import Testing

struct RuleTableVerificationTests {
    @Test
    func reportsEveryCaseWithItsRuleInputsAndOutcomeAfterAMismatchOrThrow() throws {
        let columns = RuleColumns {
            RuleColumn("Count", values: [1, 2, 3]) { $0 * 10 }
            RuleColumn("Active", values: [true])
        }
        let ruleTable = RuleTable(columns: columns, rows: [.init(3, true, action: 30), .otherwise(0)]) { count, _ in
            if count == 20 { throw SampleError.unavailable }
            return count
        }
        let failures = verificationFailures { #verifyRules(ruleTable) }
        try #require(failures.count == 2)
        #expect(failures[0].contains("R2 (Count=1, Active=true)"))
        #expect(failures[0].contains("(10, true): expected 0, actual 10"))
        #expect(failures[1].contains("operation threw unavailable"))
    }

    @Test
    func suppliedColumnArrayPreservesInputOrderAndRejectsIncorrectRuleWidthsBeforeExecution() {
        let columns = ["First", "Second"].map { RuleColumn($0, yes: 1, no: 0) }
        var visited: [[Int]] = []
        let validTable = RuleTable(columns: columns, rows: [.init([true, .any], action: 1), .otherwise(0)]) { inputs in
            visited.append(inputs)
            return inputs[0]
        }
        #verifyRules(validTable)
        #expect(visited == [[1, 1], [1, 0], [0, 1], [0, 0]])

        let ruleTable = RuleTable(columns: columns, rows: [.init([true], action: 1)]) { _ in
            Issue.record("Invalid rules reached the operation.")
            return 0
        }
        let failures = verificationFailures { #verifyRules(ruleTable) }
        #expect(failures == ["Invalid decision table: Rule R1 requires one entry per column (expected 2, found 1)."])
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
        let ruleTable = AsyncRuleTable(table, inputs: [3, 1, 2]) { value in
            await Task.yield()
            MainActor.preconditionIsolated()
            calls.append(value)
            return value == 1
        }
        let failures = await verificationFailures { await #verifyRules(ruleTable) }
        #expect(calls == [3, 1, 2])
        try #require(failures.count == 2)
        #expect(failures[0].contains("R2 (Even=false), inputs 1"))
        #expect(failures[1].contains("R1 (Even=true), inputs 2"))
    }

    private enum SampleError: Error {
        case unavailable
    }
}
