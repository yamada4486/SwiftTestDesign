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

    let initialState = SheetState.viewDetentMedium
    let fields = TransitionStateFields(
        SheetState.self,
        TransitionStateField("isSearching", \Sheet.isSearching),
        TransitionStateField("selectedDetent", \Sheet.selectedDetent),
        TransitionStateField("detents", \Sheet.detents)
    )

    var states: some StateRows {
        TransitionState(.searching, matching: .value(true), .any, .value(resizableDetents))
        TransitionState(.viewDetentMedium, false, .medium, resizableDetents)
        TransitionState(.viewDetentLarge, false, .large, resizableDetents)
        TransitionState(.editLarge, false, .large, [.large])
    }

    var events: some EventColumns {
        for source in [SheetState.viewDetentMedium, .viewDetentLarge] {
            TransitionEvent(.search, from: source, to: .searching)
            TransitionEvent(.edit, from: source, to: .editLarge)
        }
        TransitionEvent(.finishEditing, from: .editLarge, to: .viewDetentLarge)
        TransitionEvent(.requestMedium, from: .viewDetentLarge, to: .viewDetentMedium)
        TransitionEvent(.reset, from: .any, to: .viewDetentMedium)
    }
}

struct SheetTransitionTests {
    @Test
    func sheetHandlesEveryEventInEachPresentationState() throws {
        var events: [SheetEvent] = []
        var paths: [SheetState: [SheetEvent: [SheetEvent]]] = [:]
        #verifyTransitions(SheetTable(), initial: { Sheet() }, perform: { sheet, event in
            events.append(event)
            sheet.send(event)
        }, expect: { _, source, event in
            paths[source, default: [:]][event] = events
            events.removeAll()
            return true
        })

        for state in SheetState.allCases {
            let verified = try #require(paths[state])
            #expect(Set(verified.keys) == Set(SheetEvent.allCases))
        }
        #expect(paths[.editLarge]?[.requestMedium] == [.edit, .requestMedium])
    }
}

private enum SheetState: CaseIterable {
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
