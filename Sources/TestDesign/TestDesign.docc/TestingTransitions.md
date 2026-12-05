# Testing state transitions

Exercise every state and event pair by sending events from a declared initial state.

## Define the state and event types

Consider a sheet with a search flag, a selected height, and a set of allowed heights. Viewing and editing can both display a large sheet. The available heights distinguish those states because only a viewing sheet can shrink to medium. Define the states and events as test-side enums so the verifier can enumerate their cases.

```swift
private enum SheetState: CaseIterable {
    case searching, viewDetentMedium, viewDetentLarge, editLarge
}

private enum SheetEvent: CaseIterable {
    case search, edit, finishEditing, requestMedium, reset
}
```

## Describe the observable states

Create a reusable ``TransitionStates`` value with the state identifiers and observable fields. Each ``TransitionState`` row gives the expected values in ``TransitionField`` declaration order. Tables that share these observations can choose their own initial state and events.

```swift
let resizableDetents: Set<Detent> = [.medium, .large]
let states = TransitionStates(
    SheetState.self,
    observing: TransitionField("isSearching", \Sheet.isSearching),
    TransitionField("selectedDetent", \Sheet.selectedDetent),
    TransitionField("detents", \Sheet.detents)
) {
    TransitionState(.searching, matching: .value(true), .any, .value(resizableDetents))
    TransitionState(.viewDetentMedium, false, .medium, resizableDetents)
    TransitionState(.viewDetentLarge, false, .large, resizableDetents)
    TransitionState(.editLarge, false, .large, [.large])
}
```

Each case in `SheetState.allCases` needs one state row. Swift checks the number and types of values against the fields. In the searching state, `matching:` takes a ``RuleMatch`` for each field. `.any` accepts either selected height, and `.value` constrains the other fields. If either viewing state used `.any` for its selected height, an observation could match both viewing states and validation would report their names.

## Declare and verify the transitions

Pass the states, initial state, and event type to a ``TransitionTableDefinition``. Declare a ``TransitionEvent`` for each expected change. A ``TransitionTable`` binds that specification to the sheet initializer and its event handler.

```swift
let definition = TransitionTableDefinition(states: states, initialState: .viewDetentMedium, events: SheetEvent.self) {
    for source in [SheetState.viewDetentMedium, .viewDetentLarge] {
        TransitionEvent(.search, from: source, to: .searching)
        TransitionEvent(.edit, from: source, to: .editLarge)
    }
    TransitionEvent(.finishEditing, from: .editLarge, to: .viewDetentLarge)
    TransitionEvent(.requestMedium, from: .viewDetentLarge, to: .viewDetentMedium)
    TransitionEvent(.reset, from: .any, to: .viewDetentMedium)
}
let transitionTable = TransitionTable(definition, initial: { Sheet() }) { sheet, event in
    sheet.send(event)
}
#verifyTransitions(transitionTable)
```

Use a loop for rules shared by several states, as with search and edit in the viewing states. Use `from: .any` to apply reset from every state. Two rows for the same state and event are ambiguous, even when their destinations agree.

## Interpret the checks

The verifier first validates the declarations and finds a shortest path from `.viewDetentMedium` to each state in the table. If a declared state is unreachable, the macro records one table failure before creating a sheet or sending an event.

The 20 cells run in `SheetState.allCases` order, with events in `SheetEvent.allCases` order within each state. For each cell, the verifier evaluates `initial:` and checks that the sheet matches `.viewDetentMedium`. For a class, the factory must return a fresh instance each time.

For the `.viewDetentLarge × .requestMedium` cell, the shortest path sends `.edit` and then `.finishEditing` through `perform:` on the same sheet. The verifier checks for `.editLarge` after the first event and `.viewDetentLarge` after the second. On a mismatch, the macro reports the cell and the step that failed, then begins the next cell with a fresh sheet. Once the sheet reaches the source state, the verifier sends `.requestMedium` and checks for `.viewDetentMedium`.

An omitted cell still sends the event and expects the source state again. For example, the table has no rule for `.requestMedium` while editing. The verifier reaches `.editLarge` by sending `.edit`, then sends `.requestMedium` and checks that the sheet still matches `.editLarge`. A field marked `.any` may change while the object stays in its state.

If the event handler returns a value you want to check, pass an `expect:` closure to the table initializer. It receives the return value, source state, and event once the cell reaches its expected destination. Preparation events skip this check. Returning `false` or throwing records a failure at `#verifyTransitions` for that cell. The next cell starts with a fresh subject.

The table checks one path to each source state. If closing search should restore the height selected before search began, model those heights as distinct searching states when they are observable. A Swift Testing test can also open and close search on the same sheet to check that history directly.

## Reuse a specification

Call ``TransitionTableDefinition/validate()`` to check state definitions, rules, and reachability. To exercise the same definition with a different implementation, pass it to another ``TransitionTable`` with that implementation's factory and event handler. If any of `initial:`, `perform:`, or `expect:` is asynchronous, call `await #verifyTransitions(transitionTable)`. An async helper that constructs a non-`Sendable` subject can use `nonisolated(nonsending)` to run on the verifier's actor.

```swift
let transitionTable = TransitionTable(definition, initial: { Sheet() }) { sheet, event in
    await sheet.sendAsynchronously(event)
}
await #verifyTransitions(transitionTable)
```
