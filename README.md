# SwiftTestDesign

SwiftTestDesign adds decision tables and state transition tables to Swift Testing.

| When to use it | Declare | Verify |
| --- | --- | --- |
| An outcome depends on a combination of inputs | A `RuleTable` with a column for each condition and rows describing the expected outcomes | `await #verifyRules(table)` checks every feasible combination. |
| An event's effect depends on the current state | A `TransitionTable` with observable states and the expected destination for each event that changes state | `await #verifyTransitions(table)` checks every state and event pair on a fresh subject. |

Both macros validate the declarations before calling `perform`. To check a table on its own, call `try table.validate()`. [Decision rule guide](Sources/TestDesign/TestDesign.docc/TestingRules.md) · [State transition guide](Sources/TestDesign/TestDesign.docc/TestingTransitions.md)

## Installation

Version 0.3.0 requires Swift 6.4 or later and a minimum deployment target of 26 on iOS, macOS, Mac Catalyst, watchOS, tvOS, and visionOS. Add the package to your `Package.swift` dependencies.

```swift
.package(url: "https://github.com/yamada4486/SwiftTestDesign.git", from: "0.3.0")
```

The decision table and state transition examples below use the API on `main`. To run them, use `branch: "main"` in place of `from: "0.3.0"`.

Add the library product to your test target's dependencies, then import `TestDesign` and `Testing` in your test file.

```swift
.product(name: "TestDesign", package: "SwiftTestDesign")
```

## Test a shipping policy

A store offers standard and express shipping, both domestically and internationally. Only domestic standard shipping qualifies for a discount. It is free for members and for orders of $30 or more. The other services have flat fees.

Crossing destination and service with membership and the two subtotals at the discount boundary ($29.99 and $30) gives 16 cases.

| Destination and service | Member, $29.99 | Member, $30 | Nonmember, $29.99 | Nonmember, $30 |
| --- | ---: | ---: | ---: | ---: |
| Domestic standard | $0 | $0 | $5 | $0 |
| Domestic express | $10 | $10 | $10 | $10 |
| International standard | $15 | $15 | $15 | $15 |
| International express | $25 | $25 | $25 | $25 |

<details>
<summary>Shipping policy used by both examples</summary>

```swift
import Foundation

private enum Destination: CaseIterable {
    case domestic, international
}

private enum Service: CaseIterable {
    case standard, express
}

private struct ShippingPolicy {
    func shippingFeeInDollars(
        destination: Destination, service: Service, isMember: Bool, subtotalInDollars: Decimal
    ) -> Decimal {
        switch (destination, service) {
        case (.domestic, .standard): isMember || subtotalInDollars >= 30 ? 0 : 5
        case (.domestic, .express): 10
        case (.international, .standard): 15
        case (.international, .express): 25
        }
    }
}
```

</details>

### One Swift Testing method per case

Each cell in the fee table has its own `@Test` method. The 16 methods below follow the table row by row. [Runnable shipping tests](Tests/TestDesignTests/DecisionTable/ShippingFeeTests.swift)

<details>
<summary>Show the 16 individual tests</summary>

```swift
import Testing

struct ShippingFeeTests {
    private let policy = ShippingPolicy()

    @Test
    func domesticStandardMemberBelowThresholdShipsFree() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 29.99
        ) == 0)
    }

    @Test
    func domesticStandardMemberAtThresholdShipsFree() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 30
        ) == 0)
    }

    @Test
    func domesticStandardNonmemberBelowThresholdPaysFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 29.99
        ) == 5)
    }

    @Test
    func domesticStandardNonmemberAtThresholdShipsFree() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 30
        ) == 0)
    }

    @Test
    func domesticExpressMemberBelowThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: true, subtotalInDollars: 29.99
        ) == 10)
    }

    @Test
    func domesticExpressMemberAtThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: true, subtotalInDollars: 30
        ) == 10)
    }

    @Test
    func domesticExpressNonmemberBelowThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: false, subtotalInDollars: 29.99
        ) == 10)
    }

    @Test
    func domesticExpressNonmemberAtThresholdPaysTenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .domestic, service: .express, isMember: false, subtotalInDollars: 30
        ) == 10)
    }

    @Test
    func internationalStandardMemberBelowThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: true, subtotalInDollars: 29.99
        ) == 15)
    }

    @Test
    func internationalStandardMemberAtThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: true, subtotalInDollars: 30
        ) == 15)
    }

    @Test
    func internationalStandardNonmemberBelowThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: false, subtotalInDollars: 29.99
        ) == 15)
    }

    @Test
    func internationalStandardNonmemberAtThresholdPaysFifteenDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .standard, isMember: false, subtotalInDollars: 30
        ) == 15)
    }

    @Test
    func internationalExpressMemberBelowThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: true, subtotalInDollars: 29.99
        ) == 25)
    }

    @Test
    func internationalExpressMemberAtThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: true, subtotalInDollars: 30
        ) == 25)
    }

    @Test
    func internationalExpressNonmemberBelowThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: false, subtotalInDollars: 29.99
        ) == 25)
    }

    @Test
    func internationalExpressNonmemberAtThresholdPaysTwentyFiveDollars() {
        #expect(policy.shippingFeeInDollars(
            destination: .international, service: .express, isMember: false, subtotalInDollars: 30
        ) == 25)
    }
}
```

</details>

### The same 16 cases with RuleTable

Use `values:` for an exact combination and `valuesMatching:` when a rule covers several combinations. The last four methods all expect $25 for international express, so the last row uses `.any` for both membership and subtotal. It matches all four orders.

```swift
import Foundation
import TestDesign
import Testing

private struct ShippingFeeTable: RuleTable {
    typealias Fields = (Destination, Service, Bool, Bool)

    var columns: some RuleColumns {
        RuleColumn("Destination", values: Destination.allCases)
        RuleColumn("Service", values: Service.allCases)
        RuleColumn("Member", values: [true, false])
        RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
    }

    var rows: some RuleRows {
        RuleRow(valuesMatching: .value(.domestic), .value(.standard), .value(true), .any, action: 0)
        RuleRow(values: .domestic, .standard, false, true, action: 0)
        RuleRow(values: .domestic, .standard, false, false, action: 5)
        RuleRow(valuesMatching: .value(.domestic), .value(.express), .any, .any, action: 10)
        RuleRow(valuesMatching: .value(.international), .value(.standard), .any, .any, action: 15)
        RuleRow(valuesMatching: .value(.international), .value(.express), .any, .any, action: 25)
    }

    func perform(_ inputs: (Destination, Service, Bool, Decimal)) -> Decimal {
        let (destination, service, isMember, subtotal) = inputs
        return ShippingPolicy().shippingFeeInDollars(
            destination: destination, service: service, isMember: isMember, subtotalInDollars: subtotal
        )
    }
}

@Test
func shippingFeesMatchAllSixteenCombinations() async {
    await #verifyRules(ShippingFeeTable())
}
```

The six rows specify the fees. The four columns generate the 16 orders. `perform` receives one tuple per order in column order. The subtotal field in a row matches a Boolean, while the operation receives the corresponding dollar amount. `Fields` declares the column value types when they differ from the inputs to `perform`.

`perform` returns a `Decimal`, and each row’s `action:` is the expected `Decimal` fee. You can omit `expect(_:_:)` because `Decimal` conforms to `Equatable` and the default implementation compares the two fees using `==`. Remove the $5 row and the verifier reports the uncovered domestic standard order for a nonmember at $29.99. It also reports overlapping rows before calling the policy. Always write `await #verifyRules(table)`, including when `perform` is synchronous.

Implement `expect(_:_:)` in the table to compare a property of the result or allow a tolerance. Both `perform` and `expect` can be synchronous, asynchronous, or throwing. [Tolerance example](Sources/TestDesign/TestDesign.docc/TestingRules.md#compare-with-a-tolerance) · [Asynchronous search example](Sources/TestDesign/TestDesign.docc/TestingRules.md#check-a-property-of-an-asynchronous-result)

For a table with just one column, see how a song preview handles tracks lasting 29, 30, or 31 seconds with a 30-second limit. [Audio preview test](Tests/TestDesignTests/DecisionTable/AudioPreviewTests.swift)

## Test a sheet's state transitions

A sheet can show content at medium or large height, search at either height, or edit at large height only. Each `SheetStateID` case identifies a row. The table’s `values` property lists the key paths to read from the sheet. Each state row gives the expected values in that same order. Each case in `EventID.allCases` supplies a column, and each cell gives the expected destination state ID.

```swift
import TestDesign
import Testing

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

@Test
func sheetHandlesEveryEventInEachPresentationState() async {
    await #verifyTransitions(SheetTable())
}
```

The verifier reads `initialSubject` once for each of the 20 state and event pairs. For a class, return a fresh instance from the getter so each pair starts independently. To check a request for medium height while editing, the verifier checks that the sheet matches `.viewDetentMedium`, sends `.edit`, and checks for `.editLarge`. It then sends `.requestMedium` to that same sheet. Because the table omits this transition, the sheet must still match `.editLarge`.

Implement `expect(_:_:_:)` on the table to check the return value from `perform` for a particular source state and event. Always call `await #verifyTransitions(table)`, including when the methods are synchronous. Call `try SheetTable().validate()` to check the declarations and reachability on their own. [State transition guide](Sources/TestDesign/TestDesign.docc/TestingTransitions.md) · [Complete sheet test and fixture](Tests/TestDesignTests/StateTransitions/SheetTransitionTests.swift)

## Migrating from 0.3.0

### Decision tables

- Remove `.allowingWildcard()` from your columns. In `Fields` and explicit `RuleRow` types, replace each `RuleMatch<Value>` used to enable wildcards with `Value`. Omit `Fields` if the column value types now match the inputs to `perform`.
- For exact combinations, add `values:` before the first value and unwrap any `.value(...)` matches, as in `RuleRow(values: .domestic, true, action: 0)`.
- For rows with wildcards, use `valuesMatching:`, as in `RuleRow(valuesMatching: .value(.domestic), .any, action: 0)`. To pass literals directly, qualify the wildcard as in `RuleRow(valuesMatching: true, RuleMatch.any, action: 0)`.
- Both labels work with `action:`, `infeasibleBecause:`, and `unresolvedBecause:`. Keep `RuleRow.otherwise(...)` unchanged.

### State transition tables

- Rename the table property `initialStateLabel` to `initialStateID`. Update any explicit references to the types `StateLabel` and `InitialStateLabel` to `StateID` and `InitialStateID`, respectively.
- Rename the table property `fields` to `values` and the `StateFields` type alias to `StateValues`, as in `let values = StateValues(\.isSearching, \.selectedDetent, \.detents)`.
- If you refer to a transition table’s `Fields` associated type, use `Values`. Replace explicit references to `TransitionStateFields` with `TransitionStateValues` and `TransitionStateFieldContent` with `TransitionStateValueContent`.
- Change `label:` to `id:` in `TransitionState` declarations. For exact values, add `values:` before the first value, as in `TransitionState(id: .editLarge, values: false, .large, [.large])`. For rows that use `RuleMatch`, rename `matching:` to `valuesMatching:`.
- Add `id:` to the first argument of each `TransitionEvent`, for example `TransitionEvent(id: .edit, from: .viewDetentMedium, to: .editLarge)`.

## Migrating from 0.2.0

Mark the test `async` and await the verification macro for both synchronous and asynchronous table methods.

### Decision tables

- In `RuleRow` calls, add `values:` for exact combinations. For rows that use `RuleMatch`, add `valuesMatching:` or rename `matching:` to `valuesMatching:`.
- Replace `RuleTable(columns:rows:perform:)` and `AsyncRuleTable(...)` with a type conforming to `RuleTable`. Move the column and row declarations into `columns` and `rows`. Move the operation into `perform(_:)`. Multiple columns pass their inputs as one tuple. If a column maps values to a different input type, declare the column value types in `Fields`.
- If you supplied an array of columns, declare each `RuleColumn` on its own line. Replace each `RuleArrayRow` with a `RuleRow` that takes one argument per column, as in `RuleRow(valuesMatching: .value(true), .any, action: 0)`.
- For custom comparisons, move the comparison into `expect(_:_:)`. For a key-path comparison such as `\.shippingFeeInDollars`, compare `actual.shippingFeeInDollars == expected` in that method.
- If you used `DecisionTable` to classify an existing collection of fixtures, pair each input with its expected outcome and pass the cases to a parameterized Swift Testing test using `@Test(arguments:)`.

### State transition tables

- Replace `TransitionTableDefinition`, `TransitionTable(...)`, and `AsyncTransitionTable(...)` with a type conforming to `TransitionTable`. Set `initialStateID` to the ID of the starting row and move the `initial:` factory into the `initialSubject` getter.
- Move the key paths from `TransitionStates` and `TransitionField` into `values` using `StateValues(\.property, …)`. If a field used a closure to read the subject, expose that observation as a computed property and pass its key path. In `var states: some StateRows`, use `TransitionState(id:values:)` for exact values or `TransitionState(id:valuesMatching:)` for field matches, in key path order.
- Set `typealias EventID` to your event type. Move each event rule into `var events: some EventColumns` and add `id:` to its first argument, as in `TransitionEvent(id: .reset, from: .any, to: .viewDetentMedium)`. Move the `perform:` closure into `perform(_:_:)` and any `expect:` closure into `expect(_:_:_:)`. Call `await #verifyTransitions(table)`.

## Migrating from 0.1.0

For decision tables, rename `Column` to `RuleColumn`, `Rule` to `RuleRow`, and `DecisionMatch` to `RuleMatch`. Replace `Otherwise(outcome)` with `RuleRow.otherwise(outcome)` and use `await #verifyRules(table)` in place of `try verifyRules(...)`. The 0.2.0 migration steps above describe the current table declarations.

For a sequence passed to `verifyTransitions`, describe its observable states and events in a `TransitionTable`. Each cell starts with a fresh subject and follows a shortest path to its source state. To check behavior that depends on one particular sequence of events, send those events to the same subject in a Swift Testing test.

## Run the tests

Run the package's test suite from the repository root.

```sh
swift test
```

## License

SwiftTestDesign is available under the [MIT License](LICENSE.md).
