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
    private struct Sheet {
        var editing: Bool
        var selection: Int?
    }

    @Test
    func sharesStateRowsAcrossSubjectTypes() throws {
        struct EditingFlag: Equatable {
            let isEditing: Bool
        }
        let viewing = TransitionState(SheetMode.viewing, EditingFlag(isEditing: false))
        let editing = TransitionState(SheetMode.editing, matching: .value(EditingFlag(isEditing: true)))
        let sheetField = TransitionField("Editing") { (sheet: Sheet) in EditingFlag(isEditing: sheet.editing) }
        let sheetStates = TransitionStates(SheetMode.self, observing: sheetField) {
            viewing
            editing
        }
        let flagStates = TransitionStates(SheetMode.self, observing: TransitionField("Editing", \EditingFlag.self)) {
            viewing
            editing
        }

        try sheetStates.validate()
        try flagStates.validate()
    }

    @Test
    func acceptsDisjointStatesWithAnUnconstrainedField() throws {
        let states = TransitionStates(SheetMode.self, observing: TransitionField("Editing", \Sheet.editing), TransitionField("Selection", \Sheet.selection)) {
            TransitionState(.viewing, false, nil)
            TransitionState(.editing, matching: .value(true), .any)
        }

        try states.validate()
    }

    @Test
    func rejectsWildcardsWhoseIntersectionMatchesBothStates() {
        let states = TransitionStates(SheetMode.self, observing: TransitionField("Editing", \Sheet.editing), TransitionField("Selection", \Sheet.selection)) {
            TransitionState(.viewing, matching: .value(false), .any)
            TransitionState(.editing, matching: .any, .value(nil))
        }

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try states.validate()
        }
    }

    @Test
    func rejectsDistinctStatesWithTheSameExactValues() {
        let states = TransitionStates(SheetMode.self, observing: TransitionField("Selection", \Sheet.selection)) {
            TransitionState(.viewing, nil)
            TransitionState(.editing, nil)
        }

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try states.validate()
        }
    }

    @Test
    func reportsAnOmittedOrRepeatedEnumCase() {
        let missing = TransitionStates(SheetMode.self, observing: TransitionField("Editing", \Sheet.editing)) {
            TransitionState(.viewing, false)
        }
        let repeated = TransitionStates(SheetMode.self, observing: TransitionField("Editing", \Sheet.editing)) {
            TransitionState(.viewing, false)
            TransitionState(.viewing, true)
        }

        #expect(throws: TestDesignError("Missing definition for state 'editing'.")) { try missing.validate() }
        #expect(throws: TestDesignError("State 'viewing' is defined more than once.")) { try repeated.validate() }
    }
}
