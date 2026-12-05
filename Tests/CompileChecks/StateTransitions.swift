//
//  StateTransitions.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign

private enum State: CaseIterable { case off, on, any }
private enum Event: CaseIterable { case toggle, reset }
private struct Toggle {
    var enabled = false
    var count = 0
}

private func checkStateAndEventTypes() {
    let enabled = TransitionField("Enabled", \Toggle.enabled)
    let count = TransitionField("Count", \Toggle.count)
    _ = TransitionStates(State.self, observing: enabled, count) {
        TransitionState(.off, false, "zero") // expected-error {{cannot convert value of type 'String' to expected argument type 'Int'}}
    }
    _ = TransitionStates<State, Toggle>(State.self) { // expected-error {{missing argument for parameter 'observing' in call}}
        TransitionState(.off, false)
    }
    _ = TransitionStates(State.self, observing: enabled, count) {
        TransitionState(.off, false) // expected-error {{missing argument for parameter #2 in call}}
    }
    _ = TransitionStates(State.self, observing: enabled) {
        TransitionState(.off, false, 0) // expected-error {{extra argument in call}}
    }
    let states = TransitionStates(State.self, observing: enabled, count) {
        TransitionState(.off, false, 0)
        TransitionState(.on, matching: .value(true), .any)
        TransitionState(.any, false, 1)
    }
    _ = TransitionTableDefinition(states: states, initialState: .off, events: Event.self) {
        TransitionEvent(.toggle, from: State.any, to: .on)
        TransitionEvent(.reset, from: RuleMatch.any, to: .off)
    }
    _ = TransitionTableDefinition(states: states, initialState: .off, events: Event.self) {
        TransitionEvent(.absent, from: .off, to: .on) // expected-error {{type 'Event' has no member 'absent'}}
    }
}

private func checkSubjectType(_ table: TransitionTableDefinition<Toggle, State, Event>) {
    _ = TransitionTable(table, initial: { "off" }) { _, _ in } // expected-error {{cannot convert value of type 'String' to closure result type 'Toggle'}}
}

private func checkSourcesCannotBeConstructedDirectly(_ table: TransitionTableDefinition<Toggle, State, Event>) {
    _ = TransitionState<State, Bool>(.on, true, initial: Toggle(enabled: true)) // expected-error {{extra argument 'initial' in call}}
    let makeToggle = { (state: State) in Toggle(enabled: state == .on) }
    // expected-error@+1 {{missing argument for parameter 'initial' in call}}
    _ = TransitionTable(table, makeSubject: makeToggle, perform: { _, _ in }) // expected-error {{extra argument 'makeSubject' in call}}
}
