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
        var initialState = Power.on
        var rules: [TransitionEvent<EventID, Power>] = []
        let fields = TransitionStateFields(Power.self, TransitionStateField("Power", \Bool.self))

        var states: some StateRows {
            TransitionState(.off, false)
            TransitionState(.on, true)
        }

        var events: some EventColumns { rules }
    }

    @Test
    func expandsAWildcardAndExecutesOmittedCellsInDomainOrder() {
        let table = PowerTable<Signal>(rules: [TransitionEvent(.turnOff, from: .any, to: .off)])
        var cells: [String] = []
        #verifyTransitions(table, initial: { true }, perform: { enabled, signal in
            if signal == .turnOff { enabled = false }
        }, expect: { _, source, signal in
            cells.append("\(source):\(signal)")
            return true
        })
        #expect(cells == ["off:turnOff", "off:inspect", "on:turnOff", "on:inspect"])
    }

    @Test
    func distinguishesAStateNamedAnyFromAWildcardSource() {
        enum Phase: CaseIterable { case any, ready, finished }
        enum Input: CaseIterable { case prepare, reset }

        struct Table: TransitionTable {
            typealias EventID = Input

            let initialState = Phase.finished
            let fields = TransitionStateFields(Phase.self, TransitionStateField("State", \Phase.self))

            var states: some StateRows {
                for id in Phase.allCases { TransitionState(id, id) }
            }

            var events: some EventColumns {
                TransitionEvent(.prepare, from: Phase.any, to: .ready)
                TransitionEvent(.reset, from: RuleMatch.any, to: .any)
            }
        }

        #verifyTransitions(Table(), initial: { .finished }, perform: { state, event in
            switch event {
            case .prepare where state == .any: state = .ready
            case .reset: state = .any
            default: break
            }
        })
    }

    @Test
    func overlappingRulesIdentifyBothRulesEvenWithTheSameDestination() {
        let table = PowerTable<Signal>(rules: [
            TransitionEvent(.turnOff, from: .on, to: .off),
            TransitionEvent(.turnOff, from: .any, to: .off),
        ])
        #expect(throws: TestDesignError("Transitions R1 and R2 both match state 'on' and event 'turnOff'.")) {
            try table.validate()
        }
    }

    @Test
    func anEmptyRuleBlockExercisesEveryPairAsASelfTransition() {
        enum Idle: CaseIterable { case idle }
        struct IdleTable: TransitionTable {
            typealias EventID = Signal

            let initialState = Idle.idle
            let fields = TransitionStateFields(Idle.self, TransitionStateField("State", \Idle.self))

            var states: some StateRows { TransitionState(.idle, .idle) }
            var events: some EventColumns {}
        }

        var events: [Signal] = []
        #verifyTransitions(
            IdleTable(),
            initial: { .idle },
            perform: { _, event in events.append(event) }
        )
        #expect(events == [.turnOff, .inspect])
    }

    private enum SwitchPosition: CaseIterable {
        case off, on

        @TaskLocal static var reverseOrder: @Sendable () -> Bool = { false }
        static var allCases: [Self] { reverseOrder() ? [.on, .off] : [.off, .on] }
    }

    @Test
    func capturesTheStateAndEventOrderOnceBeforeRunningTheCells() {
        struct SwitchTable: TransitionTable {
            typealias EventID = SwitchPosition

            let initialState = SwitchPosition.off
            let fields = TransitionStateFields(SwitchPosition.self, TransitionStateField("Position", \SwitchPosition.self))

            var states: some StateRows {
                TransitionState(.off, .off)
                TransitionState(.on, .on)
            }

            var events: some EventColumns {
                TransitionEvent(.on, from: .any, to: .on)
                TransitionEvent(.off, from: .any, to: .off)
            }
        }

        let table = SwitchTable()
        let order = Mutex((reversed: true, reads: 0))
        var pairs: [[SwitchPosition]] = []
        SwitchPosition.$reverseOrder.withValue({
            order.withLock {
                $0.reads += 1
                return $0.reversed
            }
        }) {
            #verifyTransitions(table, initial: {
                order.withLock { $0.reversed = false }
                return .off
            }, perform: { position, event in
                position = event
            }, expect: { _, source, event in
                pairs.append([source, event])
                return true
            })
        }

        #expect(order.withLock { $0.reads } == 2)
        #expect(pairs == [[.on, .on], [.on, .off], [.off, .on], [.off, .off]])
    }

    @Test
    func rejectsAnInitialStateOutsideTheDeclaredDomain() {
        let table = PowerTable<Signal>(initialState: .disconnected)
        #expect(throws: TestDesignError("Initial state 'disconnected' is outside the state domain.")) {
            try table.validate()
        }
    }

    @Test
    func validatesReachabilityFromTheDeclaredInitialState() {
        let table = PowerTable<Signal>(initialState: .off, rules: [TransitionEvent(.turnOff, from: .on, to: .off)])
        #expect(throws: TestDesignError("State 'on' is unreachable from the initial state 'off'.")) {
            try table.validate()
        }
    }

    @Test
    func reportsRulesWhichReferToCasesOutsideTheDeclaredDomains() {
        let badSource = PowerTable<Signal>(rules: [TransitionEvent(.turnOff, from: .disconnected, to: .off)])
        let badDestination = PowerTable<Signal>(rules: [TransitionEvent(.turnOff, from: .on, to: .disconnected)])
        let badEvent = PowerTable<Signal>(rules: [TransitionEvent(.reserved, from: .on, to: .off)])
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
        #expect(throws: TestDesignError.self) { try repeated.validate() }
        #expect(throws: TestDesignError.self) { try empty.validate() }
    }
}
