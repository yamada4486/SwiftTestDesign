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

    private protocol Editable {
        init()
        var editing: Bool { get set }
    }

    private struct Sheet: Editable {
        var editing = false
        var selection: Int?
    }

    private struct SheetTable<Fields: TransitionStateFieldContent>: TransitionTable
    where Fields.StateID == SheetMode, Fields.Subject: Editable {
        typealias EventID = Action

        let initialState = SheetMode.viewing
        let fields: Fields
        let states: [Fields.StateRow]

        var events: some EventColumns {
            TransitionEvent(.edit, from: .viewing, to: .editing)
        }

        func initial() -> Fields.Subject { Fields.Subject() }

        func perform(_ subject: inout Fields.Subject, _ event: Action) {
            subject.editing = true
        }
    }

    private let sheetFields = TransitionStateFields(
        SheetMode.self,
        TransitionStateField("Editing", \Sheet.editing),
        TransitionStateField("Selection", \Sheet.selection)
    )

    @Test
    func sharesStateRowsAcrossSubjectTypes() throws {
        struct EditingFlag: Editable, Equatable {
            var editing = false
        }
        let rows = [
            TransitionState(SheetMode.viewing, EditingFlag(editing: false)),
            TransitionState(.editing, matching: .value(EditingFlag(editing: true))),
        ]
        let sheetField = TransitionStateField("Editing") { (sheet: Sheet) in EditingFlag(editing: sheet.editing) }
        let flagField = TransitionStateField("Editing", \EditingFlag.self)

        try SheetTable(fields: TransitionStateFields(SheetMode.self, sheetField), states: rows).validate()
        try SheetTable(fields: TransitionStateFields(SheetMode.self, flagField), states: rows).validate()
    }

    @Test
    func acceptsDisjointStatesWithAnUnconstrainedField() throws {
        let table = SheetTable(fields: sheetFields, states: [
            TransitionState(.viewing, false, nil),
            TransitionState(.editing, matching: .value(true), .any),
        ])

        try table.validate()
    }

    @Test
    func rejectsWildcardsWhoseIntersectionMatchesBothStates() {
        let table = SheetTable(fields: sheetFields, states: [
            TransitionState(.viewing, matching: .value(false), .any),
            TransitionState(.editing, matching: .any, .value(nil)),
        ])

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try table.validate()
        }
    }

    @Test
    func rejectsDistinctStatesWithTheSameExactValues() {
        let fields = TransitionStateFields(SheetMode.self, TransitionStateField("Selection", \Sheet.selection))
        let table = SheetTable(fields: fields, states: [
            TransitionState(.viewing, nil),
            TransitionState(.editing, nil),
        ])

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try table.validate()
        }
    }

    @Test
    func reportsAnOmittedOrRepeatedEnumCase() {
        let fields = TransitionStateFields(SheetMode.self, TransitionStateField("Editing", \Sheet.editing))
        let missing = SheetTable(fields: fields, states: [TransitionState(.viewing, false)])
        let repeated = SheetTable(fields: fields, states: [
            TransitionState(.viewing, false),
            TransitionState(.viewing, true),
        ])

        #expect(throws: TestDesignError("Missing definition for state 'editing'.")) { try missing.validate() }
        #expect(throws: TestDesignError("State 'viewing' is defined more than once.")) { try repeated.validate() }
    }
}
