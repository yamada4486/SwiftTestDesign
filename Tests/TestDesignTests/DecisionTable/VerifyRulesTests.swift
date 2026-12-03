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
    func passesRepresentativeInputsAsATupleWithTheExpectedOutcome() throws {
        var verified: [(String, Int)] = []

        try verifyRules(
            Column("Has text", yes: "AB", no: ""),
            Column("Character limit", values: [1, 2])
        ) {
            Rule(true, 1, action: false)
            Otherwise(true)
        } expect: { inputs, expected in
            let (text, limit) = inputs
            #expect((text.count <= limit) == expected)
            verified.append(inputs)
        }

        #expect(verified.elementsEqual([("AB", 1), ("AB", 2), ("", 1), ("", 2)], by: ==))
    }

    @Test
    func verifiesEachInputPropertyAgainstItsExpectedOutcomeInOrder() throws {
        let table = DecisionTable(
            Condition("Character count", values: [0, 1, 2], evaluating: \String.count)
        ) {
            Rule(0, action: true)
            Otherwise(false)
        }
        let inputs = ["AB", "", "A", "B"]
        var verified: [String] = []

        try verifyRules(table, inputs: inputs) { text, expected in
            #expect(text.isEmpty == expected)
            verified.append(text)
        }

        #expect(verified == inputs)
    }

    @Test
    func checksEachFeasibleResultBeforePerformingTheNextOperation() throws {
        var calls: [String] = []

        try verifyRules(
            Column("Registered member", yes: "member", no: "guest"),
            Column("Presents a membership card", yes: "card shown", no: "no card")
        ) {
            Rule(true, true, action: "discount")
            Rule(false, true, infeasibleBecause: "Only registered members have a membership card.")
            Otherwise("regular price")
        } perform: { membership, card in
            let input = "\(membership), \(card)"
            calls.append(input)
            return input
        } expect: { actual, expected in
            calls.append("\(actual) -> \(expected)")
        }

        #expect(calls == [
            "member, card shown", "member, card shown -> discount",
            "member, no card", "member, no card -> regular price",
            "guest, no card", "guest, no card -> regular price"
        ])
    }

    @Test
    func aMissingRulePreventsEarlierOperationsFromRunning() {
        var calls: [Int] = []

        #expect(throws: TestDesignError.self) {
            try verifyRules(Column("Books", values: [1, 2])) {
                Rule(1, action: 10)
            } perform: { count in
                calls.append(count)
                return count
            } expect: { _, expected in
                calls.append(expected)
            }
        }
        #expect(calls.isEmpty)
    }

    @Test(arguments: [Failure.operation, .verification])
    private func propagatesOperationAndVerificationErrorsBeforeTheNextCase(_ failure: Failure) {
        var calls: [String] = []

        #expect(throws: failure) {
            try verifyRules(Column("Books", values: [1, 2, 3])) {
                Otherwise(0)
            } perform: { count in
                calls.append("perform \(count)")
                if count == 2 && failure == .operation { throw failure }
                return count
            } expect: { count, _ in
                calls.append("check \(count)")
                if count == 2 { throw Failure.verification }
            }
        }
        let firstCase = ["perform 1", "check 1"]
        let secondCase = failure == .operation ? ["perform 2"] : ["perform 2", "check 2"]
        #expect(calls == firstCase + secondCase)
    }

    @Test
    @MainActor
    func asyncChecksRunInOrderOnTheCallingActorAndStopOnError() async {
        var calls: [String] = []

        await #expect(throws: Failure.verification) {
            try await verifyRules(Column("Books", values: [1, 2, 3])) {
                Rule(1, action: 10)
                Otherwise(20)
            } perform: { count in
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("perform \(count)")
                return count
            } expect: { actual, expected in
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("\(actual) -> \(expected)")
                if actual == 2 { throw Failure.verification }
            }
        }
        #expect(calls == ["perform 1", "1 -> 10", "perform 2", "2 -> 20"])
    }
}

private extension VerifyRulesTests {
    enum Failure: Error {
        case operation
        case verification
    }
}
