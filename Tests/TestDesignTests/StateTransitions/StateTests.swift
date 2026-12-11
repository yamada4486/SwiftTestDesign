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
        TransitionState(id: SheetMode.viewing, fields: false),
        TransitionState(id: .editing, fieldsMatching: .value(true)),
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

    private struct SheetTable<Fields: TransitionStateFieldContent>: TransitionTable
    where Fields.StateID == SheetMode, Fields.Subject: Editable {
        typealias EventID = Action

        let initialStateID = SheetMode.viewing
        let fields: Fields
        let states: [Fields.StateRow]

        var events: some EventColumns { StateTests.editEvent }

        var initialSubject: Fields.Subject { Fields.Subject() }

        func perform(_ subject: inout Fields.Subject, _ event: Action) {
            subject.editing = true
        }
    }

    private let sheetFields = TransitionStateFields<SheetMode, Sheet, Bool, Int?>(\.editing, \.selection)

    @Test
    func sharesStateRowsAcrossSubjectTypes() throws {
        struct EditingFlag: Editable {
            var editing = false
        }
        let sheetFields = TransitionStateFields<SheetMode, Sheet, Bool>(\.editing)
        let flagFields = TransitionStateFields<SheetMode, EditingFlag, Bool>(\.editing)

        try SheetTable(fields: sheetFields, states: Self.editingStates).validate()
        try SheetTable(fields: flagFields, states: Self.editingStates).validate()
    }

    @Test
    func acceptsDisjointStatesWithAnUnconstrainedField() throws {
        let table = SheetTable(fields: sheetFields, states: [
            TransitionState(id: .viewing, fields: false, nil),
            TransitionState(id: .editing, fieldsMatching: .value(true), .any),
        ])

        try table.validate()
    }

    @Test
    func comparesSubscriptKeyPathsByIndexWhenCheckingForDuplicateFields() throws {
        struct Table: TransitionTable {
            typealias EventID = Action

            let initialStateID = SheetMode.viewing
            var initialSubject: [Bool] { [false, false] }
            let fields: StateFields<Bool, Bool>

            var states: some StateRows {
                TransitionState(id: .viewing, fields: false, false)
                TransitionState(id: .editing, fields: true, false)
            }

            var events: some EventColumns { TransitionEvent(id: .edit, from: .viewing, to: .editing) }

            func perform(_ subject: inout [Bool], _ event: Action) { subject[0] = true }
        }

        try Table(fields: .init(\.[0], \.[1])).validate()

        let first = \[Bool].[0]
        let repeated = Table(fields: .init(first, \.[0]))
        #expect(throws: TestDesignError("Observed field '\(first)' is declared more than once.")) {
            try repeated.validate()
        }
    }

    @Test
    func rejectsWildcardsWhoseIntersectionMatchesBothStates() {
        let table = SheetTable(fields: sheetFields, states: [
            TransitionState(id: .viewing, fieldsMatching: .value(false), .any),
            TransitionState(id: .editing, fieldsMatching: .any, .value(nil)),
        ])

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try table.validate()
        }
    }

    @Test
    func rejectsDistinctStatesWithTheSameExactValues() {
        let fields = TransitionStateFields<SheetMode, Sheet, Int?>(\.selection)
        let table = SheetTable(fields: fields, states: [
            TransitionState(id: .viewing, fields: nil),
            TransitionState(id: .editing, fields: nil),
        ])

        #expect(throws: TestDesignError("States 'viewing' and 'editing' overlap on the observed fields.")) {
            try table.validate()
        }
    }

    @Test
    func reportsAnOmittedOrRepeatedEnumCase() {
        let fields = TransitionStateFields<SheetMode, Sheet, Bool>(\.editing)
        let missing = SheetTable(fields: fields, states: [TransitionState(id: .viewing, fields: false)])
        let repeated = SheetTable(fields: fields, states: [
            TransitionState(id: .viewing, fields: false),
            TransitionState(id: .viewing, fields: true),
        ])

        #expect(throws: TestDesignError("Missing definition for state 'editing'.")) { try missing.validate() }
        #expect(throws: TestDesignError("State 'viewing' is defined more than once.")) { try repeated.validate() }
    }
}
