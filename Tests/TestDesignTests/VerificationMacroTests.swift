//
//  VerificationMacroTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import TestDesign
import Testing

struct VerificationMacroTests {
    @Test
    func aStaticRuleTableCanBeSelectedAtTheMacroInvocation() async {
        await #verifyRules(
            .shipping // Shared policy fixture.
        )
    }

    @Test
    func mismatchedDecisionsReportBothInputsAtTheMacroInvocation() async {
        let table = QuantityTable()
        let captured = VerificationIssues()
        let invocationLine = #line + 2
        await withKnownIssue {
            await #verifyRules(table)
        } matching: { captured.record($0) }

        #expect(table.calls == [1, 2, 3])
        let failures = captured.issues
        #expect(failures.map(\.sourceLocation?.line) == [invocationLine, invocationLine])
        #expect(failures.allSatisfy { $0.sourceLocation?.fileID == #fileID })
        let messages = failures.flatMap { $0.comments.map(\.rawValue) }
        #expect(messages.contains { $0.contains("Quantity") && $0.contains("expected 2, actual 1") })
        #expect(messages.contains { $0.contains("Quantity") && $0.contains("expected 2, actual 3") })
    }

    @Test
    func aFailedTransitionAndItsBrokenPreparationHaveDistinctCellDiagnostics() {
        let table = SwitchTable()
        let captured = VerificationIssues()
        let invocationLine = #line + 2
        withKnownIssue {
            #verifyTransitions(table, initial: { false }, perform: { _, _ in })
        } matching: { captured.record($0) }

        let failures = captured.issues
        #expect(failures.map(\.sourceLocation?.line) == [invocationLine, invocationLine])
        let messages = failures.flatMap { $0.comments.map(\.rawValue) }
        #expect(messages.contains { $0.contains("off × press → on") && $0.contains("observed false") })
        #expect(messages.contains { $0.contains("on × press → on") && $0.contains("Preparing") })
    }

    @Test @MainActor
    func bothMacrosAwaitEachCaseOnTheCallingActor() async {
        var inputs: [Int] = []
        await #verifyRules(AsyncQuantityTable(record: { inputs.append($0) }))
        #expect(inputs == [1, 2])

        var subjectsMade = 0
        await #verifyTransitions(.powerSwitch, initial: {
            await Task.yield()
            subjectsMade += 1
            return false
        }, perform: { subject, _ in
            subject = true
        })
        #expect(subjectsMade == 2)
    }

    @Test @MainActor
    func aTableCanVerifySynchronousAndAsynchronousHandlersInTheSameTest() async {
        let table = SwitchTable()
        var sources: [SwitchPosition] = []
        #verifyTransitions(table, initial: { false }) { position, _ in
            position = true
        } expect: { _, source, _ in
            sources.append(source)
            return true
        }
        #expect(sources == [.off, .on])

        await #verifyTransitions(table, initial: { false }) { position, _ in
            await Task.yield()
            position = true
        }
    }
}

private enum SwitchPosition: CaseIterable { case off, on }
private enum SwitchEvent: CaseIterable { case press }

private struct SwitchTable: TransitionTable {
    typealias EventID = SwitchEvent

    let initialState = SwitchPosition.off
    let fields = TransitionStateFields(SwitchPosition.self, TransitionStateField("isOn", \Bool.self))

    var states: some StateRows {
        TransitionState(.off, false)
        TransitionState(.on, true)
    }

    var events: some EventColumns {
        TransitionEvent(.press, from: .off, to: .on)
    }
}

private extension TransitionTable where Self == SwitchTable {
    static var powerSwitch: Self { Self() }
}

private struct MemberShippingTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Member", values: [true, false])
    }

    var rows: some RuleRows {
        RuleRow(true, action: 0)
        RuleRow.otherwise(5)
    }

    func perform(_ isMember: Bool) -> Int { isMember ? 0 : 5 }
}

private extension RuleTable where Self == MemberShippingTable {
    static var shipping: Self { Self() }
}

private final class QuantityTable: RuleTable {
    var calls: [Int] = []

    var columns: some RuleColumns {
        RuleColumn("Quantity", values: [1, 2, 3])
    }

    var rows: some RuleRows { RuleRow.otherwise(2) }

    func perform(_ quantity: Int) -> Int {
        calls.append(quantity)
        return quantity
    }
}

private struct AsyncQuantityTable: RuleTable {
    let record: @MainActor (Int) -> Void

    var columns: some RuleColumns {
        RuleColumn("Quantity", values: [1, 2])
    }

    var rows: some RuleRows { RuleRow.otherwise(true) }

    @MainActor
    func perform(_ quantity: Int) async -> Bool {
        await Task.yield()
        record(quantity)
        return true
    }
}
