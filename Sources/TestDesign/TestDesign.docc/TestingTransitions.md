# Testing state transitions

Exercise every state and event pair by sending events from a declared initial state.

## Define the state and event IDs

Consider a sheet with a search flag, a selected height, and a set of allowed heights. Viewing and editing can both display a large sheet. The available heights distinguish those states because only a viewing sheet can shrink to medium. The test defines a `SheetStateID` case for each state it distinguishes and a `SheetEvent` case for each event it sends.

```swift
import TestDesign
import Testing

private enum SheetStateID: CaseIterable {
    case searching, viewDetentMedium, viewDetentLarge, editLarge
}

private enum SheetEvent: CaseIterable {
    case search, edit, finishEditing, requestMedium, reset
}

private enum Detent: Hashable { case medium, large }

private struct Sheet {
    var isSearching = false
    var selectedDetent = Detent.medium
    var isEditing = false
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
```

## Declare the states and events

Conform to ``TransitionTable`` and set `initialStateID` to the ID of the row that each fresh `initialSubject` should match. In the `values` property, list the key paths the verifier reads from the subject. Swift infers their root type from `initialSubject`. In `states`, pair each state ID with its expected field values in key path order using ``TransitionState``. In `events`, write one ``TransitionEvent`` for each expected change.

```swift
private struct SheetTable: TransitionTable {
    typealias EventID = SheetEvent

    let initialStateID = SheetStateID.viewDetentMedium
    var initialSubject: Sheet { Sheet() }

    let values = StateValues(\.isSearching, \.selectedDetent, \.detents)

    var states: some StateRows {
        let resizableDetents: Set<Detent> = [.medium, .large]
        TransitionState(id: .searching, valuesMatching: .value(true), .any, .value(resizableDetents))
        TransitionState(id: .viewDetentMedium, values: false, .medium, resizableDetents)
        TransitionState(id: .viewDetentLarge, values: false, .large, resizableDetents)
        TransitionState(id: .editLarge, values: false, .large, [.large])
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
```

Each case in `SheetStateID.allCases` needs one state row. For the viewing and editing states, `values:` takes the exact values in key path order. Swift checks the number and type of the expected values against those key paths. In the searching state, `valuesMatching:` takes a ``RuleMatch`` for each field. `.any` accepts either selected height, and `.value` constrains the other fields. If either viewing state used `.any` for its selected height, an observation could match both viewing states and validation would report both state IDs.

Key paths can also read computed properties. Here, `\.detents` reads the set of heights the sheet allows in its current mode.

Both `states` and `events` accept individual declarations, collections, and `for` loops. The loop above shares the search and edit rules between the two viewing states. The reset rule uses `from: .any` to apply from every state. Two explicit rules that cover the same cell are ambiguous, even when their destinations agree.

## Verify the transitions

Pass the table to `await #verifyTransitions(table)`. Use `await` even when the table methods are synchronous.

```swift
@Test
func sheetHandlesEveryEventInEachPresentationState() async {
    await #verifyTransitions(SheetTable())
}
```

## Interpret the checks

The verifier first validates the declarations and finds a shortest path from `.viewDetentMedium` to each state in the table. If a declared state is unreachable, the macro records one table failure before creating a sheet or sending an event.

At the start of verification, the four cases in `SheetStateID.allCases` supply the rows and the five cases in `SheetEvent.allCases` supply the columns. Each cell gives the expected destination for that source state and event. The verifier visits every column of a row before moving to the next row, following `allCases` order on both axes. For each of the 20 cells, it reads `initialSubject` once and checks that the sheet matches `.viewDetentMedium`. If the subject is a class, the getter must return a fresh instance on each read so changes in one cell cannot affect the next.

For the `.viewDetentLarge × .requestMedium` cell, the shortest path sends `.edit` and then `.finishEditing` through `perform(_:_:)` on the same sheet. The verifier checks for `.editLarge` after the first event and `.viewDetentLarge` after the second. On a mismatch, the macro reports the cell and the step that failed, then begins the next cell with a fresh sheet. Once the sheet reaches the source state, the verifier sends `.requestMedium` and checks for `.viewDetentMedium`.

An omitted cell still sends the event and expects the source state again. For example, the table has no rule for `.requestMedium` while editing. The verifier reaches `.editLarge` by sending `.edit`, then sends `.requestMedium` and checks that the sheet still matches `.editLarge`. A field marked `.any` may change while the object stays in its state.

To check the value returned by `perform`, implement `expect(_:_:_:)` in the table. It receives the return value, source state ID, and event ID once the cell reaches its expected destination. Preparation events skip this check. The default implementation accepts any return value. Returning `false` or throwing records a failure at `#verifyTransitions` for that cell. The next cell starts with a fresh subject.

The table checks one path to each source state. If closing search should restore the height selected before search began, model those heights as distinct searching states when they are observable. A Swift Testing test can also open and close search on the same sheet to check that history directly.

## Reuse a specification

Call ``TransitionTable/validate()`` to check state definitions, event rules, and reachability. For example, `try SheetTable().validate()` checks all 20 cells without reading `initialSubject` or sending any events. Invalid declarations throw a ``TestDesignError``.

To exercise the same specification with different implementations, supply their dependencies when constructing the table and use them in `initialSubject` or `perform(_:_:)`. If creating the subject requires asynchronous work or can fail, `initialSubject` supports a `get async throws` accessor. The `perform` and `expect` methods can also be synchronous, asynchronous, or throwing. An async helper that constructs a non-`Sendable` subject can use `nonisolated(nonsending)` to run on the verifier's actor.
