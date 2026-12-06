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
    func aStaticDecisionTableCanBeSelectedAtTheMacroInvocation() {
        #verifyRules(
            .shipping // Shared policy fixture.
        )
    }

    @Test
    func mismatchedDecisionsReportBothInputsAtTheMacroInvocation() {
        let columns = RuleColumns { RuleColumn("Quantity", values: [1, 2, 3]) }
        var calls: [Int] = []
        let table = RuleTable(columns: columns, rows: [.otherwise(2)]) { quantity in
            calls.append(quantity)
            return quantity
        }

        let captured = VerificationIssues()
        let invocationLine = #line + 2
        withKnownIssue {
            #verifyRules(table)
        } matching: { captured.record($0) }

        #expect(calls == [1, 2, 3])
        let failures = captured.issues
        #expect(failures.map(\.sourceLocation?.line) == [invocationLine, invocationLine])
        #expect(failures.allSatisfy { $0.sourceLocation?.fileID == #fileID })
        let messages = failures.flatMap { $0.comments.map(\.rawValue) }
        #expect(messages.contains { $0.contains("Quantity") && $0.contains("expected 2, actual 1") })
        #expect(messages.contains { $0.contains("Quantity") && $0.contains("expected 2, actual 3") })
    }

    @Test
    func aFailedTransitionAndItsBrokenPreparationHaveDistinctCellDiagnostics() {
        let table = Self.switchTable()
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
        let columns = RuleColumns { RuleColumn("Quantity", values: [1, 2]) }
        var inputs: [Int] = []
        await #verifyRules(.init(columns: columns, rows: [.otherwise(true)]) { input in
            await Task.yield()
            inputs.append(input)
            return true
        })
        #expect(inputs == [1, 2])

        var subjectsMade = 0
        await #verifyTransitions(Self.switchTable(), initial: {
            await Task.yield()
            subjectsMade += 1
            return false
        }, perform: { subject, _ in
            subject = true
        })
        #expect(subjectsMade == 2)
    }

    private enum SwitchPosition: CaseIterable { case off, on }
    private enum SwitchEvent: CaseIterable { case press }

    @Test @MainActor
    func aTableCanVerifySynchronousAndAsynchronousHandlersInTheSameTest() async {
        let table = Self.switchTable()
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

    private static func switchTable() -> TransitionTable<Bool, SwitchPosition, SwitchEvent> {
        let states = TransitionStates(SwitchPosition.self, observing: TransitionField("isOn", \Bool.self)) {
            TransitionState(.off, false)
            TransitionState(.on, true)
        }
        return TransitionTable(states: states, initialState: .off, events: SwitchEvent.self) {
            TransitionEvent(.press, from: .off, to: .on)
        }
    }
}

private extension RuleTable where Execution == ((Bool, String) -> Void) -> Void {
    static var shipping: Self {
        let columns = RuleColumns { RuleColumn("Member", values: [true, false]) }
        return Self(columns: columns, rows: [.init(true, action: 0), .otherwise(5)]) { $0 ? 0 : 5 }
    }
}
