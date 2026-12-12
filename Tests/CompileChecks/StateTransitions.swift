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

    var states: StateRows {
        TransitionState(id: .off, values: false, 0)
        TransitionState(id: .on, valuesMatching: .value(true), .any)
        TransitionState(id: .any, values: false, 1)
    }

    var events: EventColumns {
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

    @TransitionRowBuilder<StateRow>
    var wrongValueType: StateRows {
        TransitionState(id: .off, values: false, "zero") // expected-error {{cannot convert value of type 'String' to expected argument type 'Int'}}
    }

    @TransitionRowBuilder<StateRow>
    var missingValue: StateRows {
        TransitionState(id: .off, values: false) // expected-error {{missing argument for parameter #2 in call}}
    }

    @TransitionRowBuilder<StateRow>
    var extraValue: StateRows {
        TransitionState(id: .off, values: false, 0, true) // expected-error {{extra argument in call}}
    }

    @TransitionRowBuilder<EventColumns.Element>
    var unknownEvent: EventColumns {
        TransitionEvent(id: .absent, from: .off, to: .on) // expected-error {{type 'ToggleTable.EventID' (aka 'Event') has no member 'absent'}}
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

private func checkTransitionTypes<Table: TransitionTable>(_ table: Table) {
    let _: TransitionStateValues<Table.StateID, Table.Subject, Table.StateRow> = table.values
    let _: Table.StateID = table.initialStateID
    _ = table.values.observing(table.states) // expected-error {{'observing' is inaccessible due to 'internal' protection level}}
}

// expected-note@+1 {{add stubs for conformance}}
private struct MissingEventHandler: TransitionTable { // expected-error {{type 'MissingEventHandler' does not conform to protocol 'TransitionTable'}}
    typealias EventID = Event
    typealias Actual = Void

    let initialStateID = State.off
    let values = ToggleTable().values
    var states: StateRows { ToggleTable().states }
    var events: EventColumns { ToggleTable().events }

    var initialSubject: Toggle { Toggle() }
}

private func checkSourcesCannotBeConstructedDirectly() {
    _ = TransitionState<State, Bool>(id: .on, values: true, initial: Toggle(enabled: true)) // expected-error {{extra argument 'initial' in call}}
}
