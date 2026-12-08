# SwiftTestDesign

SwiftTestDesign adds decision tables and state transition tables to Swift Testing. With `RuleTable`, one row can describe the expected result for several cases, and Swift Testing still checks each combination of inputs.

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

### The same 16 cases with RuleTable

The last four methods all expect $25 for international express. The test marks the membership and subtotal columns with `.allowingWildcard()`. Its last row uses `.any` in both positions to cover all four orders.

```swift
import Foundation
import TestDesign
import Testing

private struct ShippingFeeTable: RuleTable {
    typealias Fields = (Destination, Service, RuleMatch<Bool>, RuleMatch<Bool>)

    var columns: some RuleColumns {
        RuleColumn("Destination", values: Destination.allCases)
        RuleColumn("Service", values: Service.allCases)
        RuleColumn("Member", values: [true, false]).allowingWildcard()
        RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99).allowingWildcard()
    }

    var rows: some RuleRows {
        RuleRow(.domestic, .standard, true, .any, action: 0)
        RuleRow(.domestic, .standard, false, true, action: 0)
        RuleRow(.domestic, .standard, false, false, action: 5)
        RuleRow(.domestic, .express, .any, .any, action: 10)
        RuleRow(.international, .standard, .any, .any, action: 15)
        RuleRow(.international, .express, .any, .any, action: 25)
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

The six rows specify the fees. The four columns generate the 16 orders. `perform` receives one tuple per order in column order. The subtotal field in a row matches a Boolean, while the operation receives the corresponding dollar amount. `Fields` declares the row cell types when they differ from the inputs to `perform`.

`perform` returns a `Decimal`, and each row’s `action:` is the expected `Decimal` fee. You can omit `expect(_:_:)` because `Decimal` conforms to `Equatable` and the default implementation compares the two fees using `==`. Remove the $5 row and the verifier reports the uncovered domestic standard order for a nonmember at $29.99. It also reports overlapping rows before calling the policy. Always write `await #verifyRules(table)`, including when `perform` is synchronous.

Implement `expect(_:_:)` in the table to compare a property of the result or allow a tolerance. Both `perform` and `expect` can be synchronous, asynchronous, or throwing. [Tolerance example](Sources/TestDesign/TestDesign.docc/TestingRules.md#compare-with-a-tolerance) · [Asynchronous search example](Sources/TestDesign/TestDesign.docc/TestingRules.md#check-a-property-of-an-asynchronous-result)

For a table with just one column, see how a song preview handles tracks lasting 29, 30, or 31 seconds with a 30-second limit. [Audio preview test](Tests/TestDesignTests/DecisionTable/AudioPreviewTests.swift)

## Test a sheet's state transitions

A sheet can show content at medium or large height, search at either height, or edit at large height only. In a type conforming to `TransitionTable`, declare what the sheet looks like in each state in `states` and how it responds to each event in `events`.

```swift
import TestDesign
import Testing

private struct SheetTable: TransitionTable {
    typealias EventID = SheetEvent

    let initialState = SheetState.viewDetentMedium
    let fields = TransitionFields(
        SheetState.self,
        TransitionField("isSearching", \Sheet.isSearching),
        TransitionField("selectedDetent", \Sheet.selectedDetent),
        TransitionField("detents", \Sheet.detents)
    )

    var states: some StateRows {
        let resizableDetents: Set<Detent> = [.medium, .large]
        TransitionState(.searching, matching: .value(true), .any, .value(resizableDetents))
        TransitionState(.viewDetentMedium, false, .medium, resizableDetents)
        TransitionState(.viewDetentLarge, false, .large, resizableDetents)
        TransitionState(.editLarge, false, .large, [.large])
    }

    var events: some EventRows {
        for source in [SheetState.viewDetentMedium, .viewDetentLarge] {
            TransitionEvent(.search, from: source, to: .searching)
            TransitionEvent(.edit, from: source, to: .editLarge)
        }
        TransitionEvent(.finishEditing, from: .editLarge, to: .viewDetentLarge)
        TransitionEvent(.requestMedium, from: .viewDetentLarge, to: .viewDetentMedium)
        TransitionEvent(.reset, from: .any, to: .viewDetentMedium)
    }
}

@Test
func sheetHandlesEveryEventInEachPresentationState() {
    #verifyTransitions(
        SheetTable(),
        initial: { Sheet() },
        perform: { sheet, event in sheet.send(event) }
    )
}
```

This test exercises all 20 state and event pairs. To check a request for medium height while editing, the verifier creates a sheet, checks that it matches `.viewDetentMedium`, sends `.edit`, and checks for `.editLarge`. It then sends `.requestMedium` to that same sheet. Because the table omits this transition, the sheet must still match `.editLarge`. [State transition guide](Sources/TestDesign/TestDesign.docc/TestingTransitions.md) · [Complete sheet test and fixture](Tests/TestDesignTests/StateTransitions/SheetTransitionTests.swift)

## Installation

The declarative `RuleTable` and `TransitionTable` APIs are on `main`. They require Swift 6.4 or later and a minimum deployment target of 26 on iOS, macOS, Mac Catalyst, watchOS, tvOS, and visionOS. Add the branch to your `Package.swift` dependencies to run these examples.

```swift
.package(url: "https://github.com/yamada4486/SwiftTestDesign.git", branch: "main")
```

Then add the `TestDesign` product to your test target's dependencies.

```swift
.product(name: "TestDesign", package: "SwiftTestDesign")
```

## Migrating from 0.1.0

For decision tables, rename `Column` to `RuleColumn`, `Rule` to `RuleRow`, and `DecisionMatch` to `RuleMatch`. Replace `Otherwise(outcome)` with `.otherwise(outcome)` in a row array or `RuleRow.otherwise(outcome)` in a rule builder.

Replace `try verifyRules(...)` with `await #verifyRules(table)` in a test with a `RuleTable`.

The old `verifyTransitions` ran a sequence of `Event` or `AsyncEvent` values in declaration order. To migrate a sequence to a table, describe the observable states and expected changes in a type conforming to `TransitionTable`. Pass the table, a fresh subject factory, and the event handler to `#verifyTransitions`. Each state and event pair runs on its own subject. For tests that depend on one particular history, write the sequence and its assertions directly in a Swift Testing test.

When a transition's `initial:`, `perform:`, or `expect:` closure is asynchronous, use `await #verifyTransitions(...)`. Both verification macros record a thrown operation error at the call site and continue with the next case.

## Migrating from 0.2.0

- For positional `RuleRow` rules, add `.allowingWildcard()` to each column that uses `.any`. Pass plain values for the other columns. If you declare a row’s type explicitly, use `RuleMatch<Value>` for each marked column. For example, a row with an `Int` outcome, an exact `Destination`, and a wildcard-enabled `Bool` has type `RuleRow<Int, Destination, RuleMatch<Bool>>`.
- Remove the `matching:` label from `RuleRow` calls. For example, write `RuleRow(.any, action: 0)` for a wildcard-enabled column.
- Replace a `TransitionTableDefinition` or the earlier `TransitionTable(states:initialState:events:rules:)` initializer on `main` with a type conforming to `TransitionTable`. Declare `initialState` and `typealias EventID`. Move the state identifier type and observed fields into `TransitionFields`, the state rows into `var states: some StateRows`, and the event rules into `var events: some EventRows`. Each verification reads the state and event domains at the start of the run.
- Pass the subject factory and handler from the former `TransitionTable` or `AsyncTransitionTable` initializer to `#verifyTransitions(table, initial: makeSubject, perform: send)`. Include `expect:` if you check the event handler's result.
- Replace `RuleTable(columns:rows:perform:)` and `AsyncRuleTable(...)` with a type conforming to `RuleTable`. Move the column and row declarations into `columns` and `rows`. Move the operation into `perform(_:)`. Multiple columns pass their inputs as one tuple. For wildcard or mapped columns, declare the row cell types in `Fields`.
- If you supplied an array of columns, declare each `RuleColumn` on its own line. Replace each `RuleArrayRow` with a `RuleRow` that takes one argument per column. For example, a row with two Boolean cells becomes `RuleRow(true, .any, action: 0)` when the second column allows wildcards. Its table declares `Fields` as `(Bool, RuleMatch<Bool>)`.
- For custom comparisons, move the comparison into `expect(_:_:)`. For a key-path comparison such as `\.shippingFeeInDollars`, compare `actual.shippingFeeInDollars == expected` in that method.
- Mark the test `async` and call `await #verifyRules(table)` for both synchronous and asynchronous methods.
- To check an existing collection of fixtures, pair each input with its expected outcome and pass the cases to a parameterized Swift Testing test using `@Test(arguments:)`.

## Run the tests

Run the package's test suite from the repository root.

```sh
swift test
```

## License

SwiftTestDesign is available under the [MIT License](LICENSE.md).
