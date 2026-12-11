//
//  SheetTransitionTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import TestDesign
import Testing

private let resizableDetents: Set<Detent> = [.medium, .large]

private struct SheetTable: TransitionTable {
    typealias EventID = SheetEvent

    let initialStateID = SheetStateID.viewDetentMedium
    var initialSubject: Sheet { Sheet() }

    let fields = StateFields(\.isSearching, \.selectedDetent, \.detents)

    var states: some StateRows {
        TransitionState(id: .searching, fieldsMatching: .value(true), .any, .value(resizableDetents))
        TransitionState(id: .viewDetentMedium, fields: false, .medium, resizableDetents)
        TransitionState(id: .viewDetentLarge, fields: false, .large, resizableDetents)
        TransitionState(id: .editLarge, fields: false, .large, [.large])
    }

    var events: some EventColumns {
        for source in [SheetStateID.viewDetentMedium, .viewDetentLarge] {
            TransitionEvent(id: .search, from: source, to: .searching)
            TransitionEvent(id: .edit, from: source, to: .editLarge)
        }
        TransitionEvent(id: .finishEditing, from: .editLarge, to: .viewDetentLarge)
        TransitionEvent(id: .requestMedium, from: .viewDetentLarge, to: .viewDetentMedium)
        TransitionEvent(id: .reset, from: .any, to: .viewDetentMedium)
    }

    func perform(_ sheet: inout Sheet, _ event: SheetEvent) {
        sheet.send(event)
    }
}

struct SheetTransitionTests {
    @Test
    func sheetHandlesEveryEventInEachPresentationState() async {
        await #verifyTransitions(SheetTable())
    }
}

private enum SheetStateID: CaseIterable {
    case searching, viewDetentMedium, viewDetentLarge, editLarge
}

private enum SheetEvent: CaseIterable {
    case search, edit, finishEditing, requestMedium, reset
}

private enum Detent: Hashable {
    case medium, large
}

private struct Sheet {
    private(set) var isSearching = false
    private(set) var selectedDetent = Detent.medium
    private var isEditing = false
    var detents: Set<Detent> { isEditing ? [.large] : [.medium, .large] }

    mutating func send(_ event: SheetEvent) {
        switch event {
        case .search where !isEditing:
            isSearching = true
        case .edit where !isSearching:
            isEditing = true
            selectedDetent = .large
        case .finishEditing:
            isEditing = false
        case .requestMedium where !isSearching && detents.contains(.medium):
            selectedDetent = .medium
        case .reset:
            self = Sheet()
        default:
            break
        }
    }
}
