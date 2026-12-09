# Testing state transitions

Exercise every state and event pair by sending events from a declared initial state.

## Define the state and event types

Consider a sheet with a search flag, a selected height, and a set of allowed heights. Viewing and editing can both display a large sheet. The available heights distinguish those states because only a viewing sheet can shrink to medium. Define the states and events as test-side enums so the verifier can enumerate their cases.

```swift
import TestDesign
import Testing

private enum SheetState: CaseIterable {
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

Conform to ``TransitionTable`` and choose the initial state and event type. In `fields`, list the state identifier type and the properties that distinguish the states. In `states`, write one ``TransitionState`` per identifier, with expected values in field order. In `events`, write one ``TransitionEvent`` for each expected change.

```swift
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
        let resizableDetents: Set<Detent> = [.medium, .large]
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

    func initial() -> Sheet {
        Sheet()
    }

    func perform(_ sheet: inout Sheet, _ event: SheetEvent) {
        sheet.send(event)
    }
}
```

Each case in `SheetState.allCases` needs one state row. Swift checks the number and types of values against the fields. In the searching state, `matching:` takes a ``RuleMatch`` for each field. `.any` accepts either selected height, and `.value` constrains the other fields. If either viewing state used `.any` for its selected height, an observation could match both viewing states and validation would report their names.

Use a loop for rules shared by several states, as with search and edit in the viewing states. Use `from: .any` to apply reset from every state. Two rules that cover the same cell are ambiguous, even when their destinations agree.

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

At the start of verification, the four cases in `SheetState.allCases` supply the rows and the five cases in `SheetEvent.allCases` supply the columns. Each cell gives the expected destination for that source state and event. The verifier visits every column of a row before moving to the next row, following `allCases` order on both axes. For each of the 20 cells, it calls `initial()` and checks that the sheet matches `.viewDetentMedium`. For a class, return a fresh instance each time.

For the `.viewDetentLarge × .requestMedium` cell, the shortest path sends `.edit` and then `.finishEditing` through `perform(_:_:)` on the same sheet. The verifier checks for `.editLarge` after the first event and `.viewDetentLarge` after the second. On a mismatch, the macro reports the cell and the step that failed, then begins the next cell with a fresh sheet. Once the sheet reaches the source state, the verifier sends `.requestMedium` and checks for `.viewDetentMedium`.

An omitted cell still sends the event and expects the source state again. For example, the table has no rule for `.requestMedium` while editing. The verifier reaches `.editLarge` by sending `.edit`, then sends `.requestMedium` and checks that the sheet still matches `.editLarge`. A field marked `.any` may change while the object stays in its state.

To check the value returned by `perform`, implement `expect(_:_:_:)` in the table. It receives the return value, source state, and event once the cell reaches its expected destination. Preparation events skip this check. The default implementation accepts any return value. Returning `false` or throwing records a failure at `#verifyTransitions` for that cell. The next cell starts with a fresh subject.

The table checks one path to each source state. If closing search should restore the height selected before search began, model those heights as distinct searching states when they are observable. A Swift Testing test can also open and close search on the same sheet to check that history directly.

## Reuse a specification

Call ``TransitionTable/validate()`` to check state definitions, rules, and reachability. To exercise the same specification with different implementations, supply their dependencies when constructing the table and use them in `initial()` or `perform(_:_:)`. The table methods can be synchronous, asynchronous, or throwing. An async helper that constructs a non-`Sendable` subject can use `nonisolated(nonsending)` to run on the verifier's actor.
