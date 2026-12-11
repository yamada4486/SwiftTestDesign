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

    let initialStateID = State.off
    let values = StateValues(\.enabled, \.count)

    var states: some StateRows {
        TransitionState(id: .off, values: false, 0)
        TransitionState(id: .on, valuesMatching: .value(true), .any)
        TransitionState(id: .any, values: false, 1)
    }

    var events: some EventColumns {
        TransitionEvent(id: .toggle, from: State.any, to: .on)
        TransitionEvent(id: .reset, from: RuleMatch.any, to: .off)
    }

    var initialSubject: Toggle { Toggle() }

    func perform(_ subject: inout Toggle, _ event: Event) {
        switch event {
        case .toggle: subject.enabled = true
        case .reset: subject = Toggle()
        }
    }

    @TransitionRowBuilder<States.Element>
    var wrongValueType: some StateRows {
        TransitionState(id: .off, values: false, "zero") // expected-error {{cannot convert value of type 'String' to expected argument type 'Int'}}
    }

    @TransitionRowBuilder<States.Element>
    var missingValue: some StateRows {
        TransitionState(id: .off, values: false) // expected-error {{missing argument for parameter #2 in call}}
    }

    @TransitionRowBuilder<States.Element>
    var extraValue: some StateRows {
        TransitionState(id: .off, values: false, 0, true) // expected-error {{extra argument in call}}
    }

    @TransitionRowBuilder<Events.Element>
    var unknownEvent: some EventColumns {
        TransitionEvent(id: .absent, from: .off, to: .on) // expected-error {{type 'Event' has no member 'absent'}}
    }
}

private func checkAtLeastOneKeyPathIsRequired() {
    _ = ToggleTable.StateValues<Bool>() // expected-error {{missing argument for parameter #1 in call}}
}

private func checkKeyPathRootsMatchTheSubject() {
    _ = ToggleTable.StateValues(\.enabled, \String.count) // expected-error {{cannot convert value of type 'KeyPath<String, Int>' to expected argument type 'KeyPath<Toggle, Int>'}} expected-note {{arguments to generic parameter 'Root'}}
}

private func checkSendableTransitionDeclarations() {
    func requireSendable<T: Sendable>(_ value: T) {}
    requireSendable(TransitionState(id: State.on, valuesMatching: .value(true), RuleMatch<Int>.any))
    requireSendable(TransitionEvent(id: Event.reset, from: RuleMatch.any, to: State.off))
}

private struct DomainWithoutInitialSubject: TransitionTableDomain {
    typealias EventID = Event

    let initialStateID = State.off
    let values = ToggleTable().values
}

private func checkStandaloneStateDefinitionsAreUnavailable() {
    _ = TransitionStates(State.self, observing: \Toggle.enabled) { // expected-error {{cannot find 'TransitionStates' in scope}}
        TransitionState(id: State.off, values: false)
    }
}

// expected-note@+1 {{add stubs for conformance}}
private struct MissingEventHandler: TransitionTable { // expected-error {{type 'MissingEventHandler' does not conform to protocol 'TransitionTable'}}
    typealias EventID = Event
    typealias Actual = Void

    let initialStateID = State.off
    let values = ToggleTable().values
    var states: some StateRows { ToggleTable().states }
    var events: some EventColumns { ToggleTable().events }

    var initialSubject: Toggle { Toggle() }
}

private func checkSourcesCannotBeConstructedDirectly() {
    _ = TransitionState<State, Bool>(id: .on, values: true, initial: Toggle(enabled: true)) // expected-error {{extra argument 'initial' in call}}
}

private func checkOperationsBelongToTheTable(_ table: ToggleTable) {
    #verifyTransitions(table, initial: { Toggle() }, perform: { _, _ in }) // expected-error {{extra arguments at positions #2, #3 in call}}
}
