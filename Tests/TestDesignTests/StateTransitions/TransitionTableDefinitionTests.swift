//
//  TransitionTableDefinitionTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import TestDesign
import Testing

struct TransitionTableDefinitionTests {
    private enum Power: CaseIterable {
        case off, on, disconnected
        static let allCases: [Self] = [.off, .on]
    }

    private enum Signal: CaseIterable {
        case turnOff, inspect, reserved
        static let allCases: [Self] = [.turnOff, .inspect]
    }

    private var states: TransitionStates<Power, Bool> {
        TransitionStates(Power.self, observing: TransitionField("Power", { (enabled: Bool) in enabled })) {
            TransitionState(.off, false)
            TransitionState(.on, true)
        }
    }

    @Test
    func expandsAWildcardAndExecutesOmittedCellsInDomainOrder() {
        let table = TransitionTableDefinition(states: states, initialState: .on, events: Signal.self) {
            TransitionEvent(.turnOff, from: .any, to: .off)
        }
        var cells: [String] = []
        let verification = TransitionTable(table, initial: { true }) { enabled, signal in
            if signal == .turnOff { enabled = false }
        } expect: { _, source, signal in
            cells.append("\(source):\(signal)")
            return true
        }
        #verifyTransitions(verification)
        #expect(cells == ["off:turnOff", "off:inspect", "on:turnOff", "on:inspect"])
    }

    @Test
    func distinguishesAStateNamedAnyFromAWildcardSource() {
        enum StateID: CaseIterable { case any, ready, finished }
        enum Input: CaseIterable { case prepare, reset }

        let states = TransitionStates(StateID.self, observing: TransitionField("State", \StateID.self)) {
            for id in StateID.allCases {
                TransitionState(id, id)
            }
        }
        let table = TransitionTableDefinition(states: states, initialState: .finished, events: Input.self) {
            TransitionEvent(.prepare, from: StateID.any, to: .ready)
            TransitionEvent(.reset, from: RuleMatch.any, to: .any)
        }

        let verification = TransitionTable(table, initial: { .finished }) { state, event in
            switch event {
            case .prepare where state == .any: state = .ready
            case .reset: state = .any
            default: break
            }
        }
        #verifyTransitions(verification)
    }

    @Test
    func overlappingRulesIdentifyBothRulesEvenWithTheSameDestination() {
        let table = TransitionTableDefinition(states: states, initialState: .on, events: Signal.self) {
            TransitionEvent(.turnOff, from: .on, to: .off)
            TransitionEvent(.turnOff, from: .any, to: .off)
        }
        #expect(throws: TestDesignError("Transitions R1 and R2 both match state 'on' and event 'turnOff'.")) {
            try table.validate()
        }
    }

    @Test
    func anEmptyRuleBlockExercisesEveryPairAsASelfTransition() {
        enum Idle: CaseIterable { case idle }
        let states = TransitionStates(Idle.self, observing: TransitionField("State", \Idle.self)) {
            TransitionState(.idle, .idle)
        }
        let table = TransitionTableDefinition(states: states, initialState: .idle, events: Signal.self) {}
        var events: [Signal] = []
        let verification = TransitionTable(table, initial: { .idle }) { _, event in
            events.append(event)
        }
        #verifyTransitions(verification)
        #expect(events == [.turnOff, .inspect])
    }

    private enum SwitchPosition: CaseIterable {
        case off, on

        @TaskLocal static var reverseOrder = false
        static var allCases: [Self] { reverseOrder ? [.on, .off] : [.off, .on] }
    }

    @Test
    func usesTheStateAndEventOrderCapturedAtDeclaration() {
        let table = SwitchPosition.$reverseOrder.withValue(true) {
            let states = TransitionStates(SwitchPosition.self, observing: TransitionField("Position", \SwitchPosition.self)) {
                for position in SwitchPosition.allCases {
                    TransitionState(position, position)
                }
            }
            return TransitionTableDefinition(states: states, initialState: .off, events: SwitchPosition.self) {
                TransitionEvent(.on, from: .any, to: .on)
                TransitionEvent(.off, from: .any, to: .off)
            }
        }

        var pairs: [[SwitchPosition]] = []
        let verification = TransitionTable(table, initial: { .off }) { position, event in
            position = event
        } expect: { _, source, event in
            pairs.append([source, event])
            return true
        }
        #verifyTransitions(verification)
        #expect(pairs == [[.on, .on], [.on, .off], [.off, .on], [.off, .off]])
    }

    @Test
    func rejectsAnInitialStateOutsideTheDeclaredDomain() {
        let table = TransitionTableDefinition(states: states, initialState: .disconnected, events: Signal.self) {}
        #expect(throws: TestDesignError("Initial state 'disconnected' is outside the state domain.")) {
            try table.validate()
        }
    }

    @Test
    func validatesReachabilityFromTheDeclaredInitialState() {
        let table = TransitionTableDefinition(states: states, initialState: .off, events: Signal.self) {
            TransitionEvent(.turnOff, from: .on, to: .off)
        }
        #expect(throws: TestDesignError("State 'on' is unreachable from the initial state 'off'.")) {
            try table.validate()
        }
    }

    @Test
    func reportsRulesWhichReferToCasesOutsideTheDeclaredDomains() {
        let badSource = TransitionTableDefinition(states: states, initialState: .on, events: Signal.self) {
            TransitionEvent(.turnOff, from: .disconnected, to: .off)
        }
        let badDestination = TransitionTableDefinition(states: states, initialState: .on, events: Signal.self) {
            TransitionEvent(.turnOff, from: .on, to: .disconnected)
        }
        let badEvent = TransitionTableDefinition(states: states, initialState: .on, events: Signal.self) {
            TransitionEvent(.reserved, from: .on, to: .off)
        }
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
        let repeated = TransitionTableDefinition(states: states, initialState: .on, events: RepeatedSignal.self) {}
        let empty = TransitionTableDefinition(states: states, initialState: .on, events: NoSignal.self) {}
        #expect(throws: TestDesignError.self) { try repeated.validate() }
        #expect(throws: TestDesignError.self) { try empty.validate() }
    }
}
