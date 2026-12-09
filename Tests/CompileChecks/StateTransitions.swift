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

private struct ToggleTable: TransitionTable {
    typealias EventID = Event

    let initialState = State.off
    let fields = TransitionStateFields(
        State.self,
        TransitionStateField("Enabled", \Toggle.enabled),
        TransitionStateField("Count", \Toggle.count)
    )

    var states: some StateRows {
        TransitionState(.off, false, 0)
        TransitionState(.on, matching: .value(true), .any)
        TransitionState(.any, false, 1)
    }

    var events: some EventColumns {
        TransitionEvent(.toggle, from: State.any, to: .on)
        TransitionEvent(.reset, from: RuleMatch.any, to: .off)
    }

    @TransitionRowBuilder<States.Element>
    var wrongFieldType: some StateRows {
        TransitionState(.off, false, "zero") // expected-error {{cannot convert value of type 'String' to expected argument type 'Int'}}
    }

    @TransitionRowBuilder<States.Element>
    var missingField: some StateRows {
        TransitionState(.off, false) // expected-error {{missing argument for parameter #2 in call}}
    }

    @TransitionRowBuilder<States.Element>
    var extraField: some StateRows {
        TransitionState(.off, false, 0, true) // expected-error {{extra argument in call}}
    }

    @TransitionRowBuilder<Events.Element>
    var unknownEvent: some EventColumns {
        TransitionEvent(.absent, from: .off, to: .on) // expected-error {{type 'Event' has no member 'absent'}}
    }
}

private func checkFieldsAreRequired() {
    _ = TransitionStateFields<State, Toggle, Bool>(State.self) // expected-error {{missing argument for parameter #2 in call}}
}

private func checkStandaloneStateDefinitionsAreUnavailable() {
    _ = TransitionStates(State.self, observing: TransitionStateField("Enabled", \Toggle.enabled)) { // expected-error {{cannot find 'TransitionStates' in scope}}
        TransitionState(State.off, false)
    }
}

private func checkSubjectType(_ table: ToggleTable) {
    #verifyTransitions(table, initial: { "off" }, perform: { _, _ in }) // expected-error {{cannot convert value of type 'String' to closure result type 'Toggle'}}
}

private func checkSourcesCannotBeConstructedDirectly(_ table: ToggleTable) {
    _ = TransitionState<State, Bool>(.on, true, initial: Toggle(enabled: true)) // expected-error {{extra argument 'initial' in call}}
    let makeToggle = { (state: State) in Toggle(enabled: state == .on) }
    // expected-error@+1 {{missing argument for parameter 'initial' in macro expansion}}
    #verifyTransitions(table, makeSubject: makeToggle, perform: { _, _ in }) // expected-error {{extra argument 'makeSubject' in macro expansion}}
}
