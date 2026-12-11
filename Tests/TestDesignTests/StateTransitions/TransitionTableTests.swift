//
//  TransitionTableTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import Synchronization
import TestDesign
import Testing

struct TransitionTableTests {
    private enum Power: CaseIterable {
        case off, on, disconnected
        static let allCases: [Self] = [.off, .on]
    }

    private enum Signal: CaseIterable {
        case turnOff, inspect, reserved
        static let allCases: [Self] = [.turnOff, .inspect]
    }

    private struct PowerTable<EventID: CaseIterable & Hashable>: TransitionTable {
        var initialStateID = Power.on
        var rules: [TransitionEvent<EventID, Power>] = []
        let values = StateValues(\.self)
        var turnOffEvent: EventID?
        var record: (Power, EventID) -> Void = { _, _ in }

        var states: some StateRows {
            TransitionState(id: .off, values: false)
            TransitionState(id: .on, values: true)
        }

        var events: some EventColumns { rules }

        var initialSubject: Bool { initialStateID == .on }

        func perform(_ enabled: inout Bool, _ event: EventID) {
            if event == turnOffEvent { enabled = false }
        }

        func expect(_ result: Void, _ source: Power, _ event: EventID) -> Bool {
            record(source, event)
            return true
        }
    }

    @Test
    func expandsAWildcardAndExecutesOmittedCellsInDomainOrder() async {
        var cells: [String] = []
        let table = PowerTable<Signal>(
            rules: [TransitionEvent(id: .turnOff, from: .any, to: .off)],
            turnOffEvent: .turnOff,
            record: { cells.append("\($0):\($1)") }
        )
        await #verifyTransitions(table)
        #expect(cells == ["off:turnOff", "off:inspect", "on:turnOff", "on:inspect"])
    }

    @Test
    func distinguishesAStateNamedAnyFromAWildcardSource() async {
        enum Phase: CaseIterable { case any, ready, finished }
        enum Input: CaseIterable { case prepare, reset }

        struct Table: TransitionTable {
            typealias EventID = Input

            let initialStateID = Phase.finished
            let values = StateValues(\.self)

            var states: some StateRows {
                for phase in Phase.allCases { TransitionState(id: phase, values: phase) }
            }

            var events: some EventColumns {
                TransitionEvent(id: .prepare, from: Phase.any, to: .ready)
                TransitionEvent(id: .reset, from: RuleMatch.any, to: .any)
            }

            var initialSubject: Phase { .finished }

            func perform(_ state: inout Phase, _ event: Input) {
                switch event {
                case .prepare where state == .any: state = .ready
                case .reset: state = .any
                default: break
                }
            }
        }

        await #verifyTransitions(Table())
    }

    @Test
    func overlappingRulesIdentifyBothRulesEvenWithTheSameDestination() {
        let table = PowerTable<Signal>(rules: [
            TransitionEvent(id: .turnOff, from: .on, to: .off),
            TransitionEvent(id: .turnOff, from: .any, to: .off),
        ])
        #expect(throws: TestDesignError("Transitions R1 and R2 both match state 'on' and event 'turnOff'.")) {
            try table.validate()
        }
    }

    @Test
    func anEmptyRuleBlockExercisesEveryPairAsASelfTransition() async {
        enum Idle: CaseIterable { case idle }
        final class IdleTable: TransitionTable {
            typealias EventID = Signal

            let initialStateID = Idle.idle
            let values = StateValues(\.self)

            var states: some StateRows { TransitionState(id: .idle, values: .idle) }
            var events: some EventColumns {}

            var sent: [Signal] = []

            var initialSubject: Idle { .idle }

            func perform(_ subject: inout Idle, _ event: Signal) {
                sent.append(event)
            }
        }

        let table = IdleTable()
        await #verifyTransitions(table)
        #expect(table.sent == [.turnOff, .inspect])
    }

    private enum SwitchPosition: CaseIterable {
        case off, on

        @TaskLocal static var reverseOrder: @Sendable () -> Bool = { false }
        static var allCases: [Self] { reverseOrder() ? [.on, .off] : [.off, .on] }
    }

    @Test
    func capturesTheStateAndEventOrderOnceBeforeRunningTheCells() async {
        struct SwitchTable: TransitionTable {
            typealias EventID = SwitchPosition

            let initialStateID = SwitchPosition.off
            let values = StateValues(\.self)
            let restoreOrder: () -> Void
            let record: (SwitchPosition, SwitchPosition) -> Void

            var states: some StateRows {
                TransitionState(id: .off, values: .off)
                TransitionState(id: .on, values: .on)
            }

            var events: some EventColumns {
                TransitionEvent(id: .on, from: .any, to: .on)
                TransitionEvent(id: .off, from: .any, to: .off)
            }

            var initialSubject: SwitchPosition {
                restoreOrder()
                return .off
            }

            func perform(_ position: inout SwitchPosition, _ event: SwitchPosition) {
                position = event
            }

            func expect(_ result: Void, _ source: SwitchPosition, _ event: SwitchPosition) -> Bool {
                record(source, event)
                return true
            }
        }

        let order = Mutex((reversed: true, reads: 0))
        var pairs: [[SwitchPosition]] = []
        let table = SwitchTable(
            restoreOrder: { order.withLock { $0.reversed = false } },
            record: { pairs.append([$0, $1]) }
        )
        await SwitchPosition.$reverseOrder.withValue({
            order.withLock {
                $0.reads += 1
                return $0.reversed
            }
        }) {
            await #verifyTransitions(table)
        }

        #expect(order.withLock { $0.reads } == 2)
        #expect(pairs == [[.on, .on], [.on, .off], [.off, .on], [.off, .off]])
    }

    @Test
    func rejectsAnInitialStateOutsideTheDeclaredDomain() {
        let table = PowerTable<Signal>(initialStateID: .disconnected)
        #expect(throws: TestDesignError("Initial state 'disconnected' is outside the state domain.")) {
            try table.validate()
        }
    }

    @Test
    func validatesReachabilityFromTheDeclaredInitialState() {
        let table = PowerTable<Signal>(initialStateID: .off, rules: [TransitionEvent(id: .turnOff, from: .on, to: .off)])
        #expect(throws: TestDesignError("State 'on' is unreachable from the initial state 'off'.")) {
            try table.validate()
        }
    }

    @Test
    func reportsRulesWhichReferToCasesOutsideTheDeclaredDomains() {
        let badSource = PowerTable<Signal>(rules: [TransitionEvent(id: .turnOff, from: .disconnected, to: .off)])
        let badDestination = PowerTable<Signal>(rules: [TransitionEvent(id: .turnOff, from: .on, to: .disconnected)])
        let badEvent = PowerTable<Signal>(rules: [TransitionEvent(id: .reserved, from: .on, to: .off)])
        #expect(throws: TestDesignError("Transition R1 refers to an undeclared source 'disconnected'.")) {
            try badSource.validate()
        }
        #expect(throws: TestDesignError("Transition R1 refers to an undeclared destination 'disconnected'.")) {
            try badDestination.validate()
        }
        #expect(throws: TestDesignError("Transition R1 refers to an undeclared event 'reserved'.")) {
            try badEvent.validate()
        }
    }

    private enum RepeatedSignal: CaseIterable {
        case reset
        static let allCases: [Self] = [.reset, .reset]
    }
    private enum NoSignal: Hashable, CaseIterable {}

    @Test
    func requiresANonemptyEventDomainOfUniqueValues() {
        let repeated = PowerTable<RepeatedSignal>()
        let empty = PowerTable<NoSignal>()
        #expect(throws: TestDesignError("Value 'reset' appears more than once in EventID.allCases.")) {
            try repeated.validate()
        }
        #expect(throws: TestDesignError("EventID.allCases must contain at least one value.")) {
            try empty.validate()
        }
    }

    @Test
    func rejectsANonreflexiveStateIDBeforeMatchingStateRows() {
        struct Identifier: Hashable, CaseIterable {
            let value: Double
            static let allCases = [Identifier(value: .nan)]
        }
        struct Table: TransitionTable {
            typealias EventID = Signal

            let initialStateID = Identifier(value: .nan)
            let values = StateValues(\.self)
            var initialSubject: Bool { false }
            var states: some StateRows { TransitionState(id: initialStateID, values: false) }
            var events: some EventColumns {}
            func perform(_ subject: inout Bool, _ event: Signal) {}
        }

        let table = Table()
        #expect(throws: TestDesignError("Value '\(table.initialStateID)' in StateID.allCases does not compare equal to itself.")) {
            try table.validate()
        }
    }
}
