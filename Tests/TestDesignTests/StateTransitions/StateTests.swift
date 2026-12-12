//
//  StateTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import TestDesign
import Testing

struct StateTests {
    private enum SheetMode: CaseIterable { case viewing, editing }
    private enum Action: CaseIterable { case edit }

    private static let editingStates = [
        TransitionState(id: SheetMode.viewing, values: false),
        TransitionState(id: .editing, valuesMatching: .value(true)),
    ]
    private static let editEvent = TransitionEvent(id: Action.edit, from: SheetMode.viewing, to: .editing)

    private protocol Editable {
        init()
        var editing: Bool { get set }
    }

    private struct Sheet: Editable {
        var editing = false
        var selection: Int?
    }

    private struct SheetTable<Values: TransitionStateValueContent>: TransitionTable
    where Values.StateID == SheetMode, Values.Subject: Editable {
        typealias EventID = Action

        let initialStateID = SheetMode.viewing
        let values: Values
        let states: [Values.StateRow]

        var events: some EventColumns { StateTests.editEvent }

        var initialSubject: Values.Subject { Values.Subject() }

        func perform(_ subject: inout Values.Subject, _ event: Action) {
            subject.editing = true
        }
    }

    private let sheetValues = TransitionStateValues<SheetMode, Sheet, Bool, Int?>(\.editing, \.selection)

    @Test
    func sharesStateRowsAcrossSubjectTypes() throws {
        struct EditingFlag: Editable {
            var editing = false
        }
        let sheetValues = TransitionStateValues<SheetMode, Sheet, Bool>(\.editing)
        let flagValues = TransitionStateValues<SheetMode, EditingFlag, Bool>(\.editing)

        try SheetTable(values: sheetValues, states: Self.editingStates).validate()
        try SheetTable(values: flagValues, states: Self.editingStates).validate()
    }

    @Test
    func acceptsDisjointStatesWithAnUnconstrainedField() throws {
        let table = SheetTable(values: sheetValues, states: [
            TransitionState(id: .viewing, values: false, nil),
            TransitionState(id: .editing, valuesMatching: true, RuleMatch.any),
        ])

        try table.validate()
    }

    @Test
    func comparesSubscriptKeyPathsByIndexWhenCheckingForDuplicateFields() throws {
        struct Table: TransitionTable {
            typealias EventID = Action

            let initialStateID = SheetMode.viewing
            var initialSubject: [Bool] { [false, false] }
            let values: StateValues<Bool, Bool>

            var states: some StateRows {
                TransitionState(id: .viewing, values: false, false)
                TransitionState(id: .editing, values: true, false)
            }

            var events: some EventColumns { TransitionEvent(id: .edit, from: .viewing, to: .editing) }

            func perform(_ subject: inout [Bool], _ event: Action) { subject[0] = true }
        }

        try Table(values: .init(\.[0], \.[1])).validate()

        let first = \[Bool].[0]
        let repeated = Table(values: .init(first, \.[0]))
        #expect(throws: TestDesignError("Observed field '\(first)' is declared more than once.")) {
            try repeated.validate()
        }
    }

    @Test
    func rejectsWildcardsWhoseIntersectionMatchesBothStates() {
        let table = SheetTable(values: sheetValues, states: [
            TransitionState(id: .viewing, valuesMatching: .value(false), .any),
            TransitionState(id: .editing, valuesMatching: .any, .value(nil)),
        ])

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try table.validate()
        }
    }

    @Test
    func rejectsDistinctStatesWithTheSameExactValues() {
        let values = TransitionStateValues<SheetMode, Sheet, Int?>(\.selection)
        let table = SheetTable(values: values, states: [
            TransitionState(id: .viewing, values: nil),
            TransitionState(id: .editing, values: nil),
        ])

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try table.validate()
        }
    }

    @Test
    func reportsAnOmittedOrRepeatedEnumCase() {
        let values = TransitionStateValues<SheetMode, Sheet, Bool>(\.editing)
        let missing = SheetTable(values: values, states: [TransitionState(id: .viewing, values: false)])
        let repeated = SheetTable(values: values, states: [
            TransitionState(id: .viewing, values: false),
            TransitionState(id: .viewing, values: true),
        ])

        #expect(throws: TestDesignError("Missing definition for state 'editing'.")) { try missing.validate() }
        #expect(throws: TestDesignError("State 'viewing' is defined more than once.")) { try repeated.validate() }
    }
}
