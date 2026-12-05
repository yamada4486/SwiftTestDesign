# SwiftTestDesign

SwiftTestDesign helps you apply decision table and state transition testing with Swift Testing. It checks decision tables for missing or overlapping rules. A state transition table defines observable states and valid transitions, then exercises every state and event pair against your implementation.

## Installation

Version `0.2.0` requires Swift 6.4 or later and a minimum deployment target of 26 on iOS, macOS, Mac Catalyst, watchOS, tvOS, and visionOS.

Add the package to your `Package.swift` dependencies.

```swift
.package(url: "https://github.com/yamada4486/SwiftTestDesign.git", from: "0.2.0")
```

Then add the `TestDesign` product to your test target's dependencies.

```swift
.product(name: "TestDesign", package: "SwiftTestDesign")
```

## Migrating from 0.1.0

For decision tables, rename `Column` to `RuleColumn`, `Rule` to `RuleRow`, `Condition` to `DecisionCondition`, and `DecisionMatch` to `RuleMatch`. Replace `Otherwise(outcome)` with `.otherwise(outcome)` in a row array or `RuleRow.otherwise(outcome)` in a rule builder.

Replace `try verifyRules(...)` with `#verifyRules(table)`. Construct the table with `RuleTable(columns:rows:perform:)` for generated cases or `RuleTable(_:inputs:perform:)` for an existing decision table and its inputs. The default comparison uses `==`. For a custom comparison, return a `Bool` from `expect:`.

The old `verifyTransitions` ran a sequence of `Event` or `AsyncEvent` values in declaration order. To migrate a sequence to a table, describe the observable states with `TransitionStates` and declare the expected changes in a `TransitionTableDefinition`. Pass the definition, a fresh subject factory, and the event handler to `TransitionTable`, then call `#verifyTransitions(table)`. Each state and event pair runs on its own subject. For tests that depend on one particular history, write the sequence and its assertions directly in a Swift Testing test.

When a rule's `perform:` or `expect:` closure is asynchronous, pass it to `RuleTable` and call `await #verifyRules(table)`. This overload was added after `0.2.0`. The `AsyncRuleTable` name from `0.2.0` remains available. Swift infers the execution type at construction. If a helper declares a synchronous table as its return type, update `-> RuleTable` to `-> RuleTable<SynchronousRuleExecution>`.

For asynchronous state transitions, use `AsyncTransitionTable` and call `await #verifyTransitions(table)`. Both verification macros record a thrown operation error at the call site and continue with the next case.

## Test a shipping policy

Suppose shipping costs $5. Members get free shipping on every order, and nonmembers get free shipping on orders of $30 or more. The test checks both membership statuses at $29.99 and $30.

```swift
import Foundation
import TestDesign
import Testing

private struct ShippingPolicy {
    let standardFeeInDollars: Decimal

    func shippingFeeInDollars(isMember: Bool, subtotalInDollars: Decimal) -> Decimal {
        isMember || subtotalInDollars >= 30 ? 0 : standardFeeInDollars
    }
}

@Test
func membersAndOrdersAtOrAboveTheThresholdShipFree() {
    let columns = RuleColumns {
        RuleColumn("Member", values: [true, false])
        RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
    }
    let rows: [RuleRow<Decimal, Bool, Bool>] = [
        .init(.value(true), .any, action: 0),
        .init(false, true, action: 0),
        .otherwise(5)
    ]
    let policy = ShippingPolicy(standardFeeInDollars: 5)
    let ruleTable = RuleTable(columns: columns, rows: rows, perform: policy.shippingFeeInDollars)

    #verifyRules(ruleTable)
}
```

The method takes a `Bool` and a `Decimal` in column order, so you can pass `policy.shippingFeeInDollars` directly to `perform:`. If those inputs initialize an order with a computed shipping fee, use `perform: Order.init, expect: \.shippingFeeInDollars` to compare that property with each row's expected fee. The key-path form of `expect:` was added after `0.2.0`.

The first row gives members free shipping at either subtotal. The second gives nonmembers free shipping at the threshold. A nonmember with a $29.99 subtotal pays $5 for shipping. The macro compares the actual and expected fee for each of the four combinations. A failing expectation identifies the case and both fees. Gaps or overlapping rules are reported before calculating any fees. `RuleTable` also accepts an existing Swift array of columns when all columns have the same value and input types.

The decision-rule guide also shows how to [pass a binary operator](Sources/TestDesign/TestDesign.docc/TestingRules.md#pass-an-operator), [compare with a tolerance](Sources/TestDesign/TestDesign.docc/TestingRules.md#compare-with-a-tolerance), and [check a property of an async result](Sources/TestDesign/TestDesign.docc/TestingRules.md#check-a-property-of-an-asynchronous-result).

For a table with just one column, see how a song preview handles tracks lasting 29, 30, or 31 seconds with a 30-second limit. [Shipping fee test](Tests/TestDesignTests/DecisionTable/ShippingFeeTests.swift) · [Audio preview test](Tests/TestDesignTests/DecisionTable/AudioPreviewTests.swift)

## Test a sheet's state transitions

A sheet can show content at medium or large height, search at either height, or edit at large height only. Define the observable states once and pass them to each transition table that uses them.

```swift
private let resizableDetents: Set<Detent> = [.medium, .large]

struct SheetTransitionTests {
    private let states = TransitionStates(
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

    @Test
    func sheetHandlesEveryEventInEachPresentationState() {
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
    }
}
```

This test exercises all 20 state and event pairs. To check a request for medium height while editing, the verifier creates a sheet, checks that it matches `.viewDetentMedium`, sends `.edit`, and checks for `.editLarge`. It then sends `.requestMedium` to that same sheet. Because the table omits this transition, the sheet must still match `.editLarge`. [State transition guide](Sources/TestDesign/TestDesign.docc/TestingTransitions.md) · [Complete sheet test and fixture](Tests/TestDesignTests/StateTransitions/SheetTransitionTests.swift)

## Run the tests

Run the package's test suite from the repository root.

```sh
swift test
```

## License

SwiftTestDesign is available under the [MIT License](LICENSE.md).
