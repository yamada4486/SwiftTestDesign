# Testing decision rules

Turn a policy into a decision table and test its outcomes at the boundaries where they change.

## Choose conditions and representative values

Suppose members always get free shipping. Nonmembers pay $5 on orders below $30 and get free shipping on orders of $30 or more. Use $29.99 and $30 as representative subtotals to check the last cent below the threshold and the first subtotal that qualifies.

| Member | Subtotal of at least $30 | Expected shipping fee |
| --- | --- | --- |
| Yes | Either | $0 |
| No | Yes | $0 |
| No | No | $5 |

## Generate cases from the columns

Pass a ``RuleColumns`` value to `columns:` and an array of ``RuleRow`` values to `rows:`. Each row supplies one entry per column and an expected fee. The Swift examples use `Decimal` for dollar amounts.

```swift
import Foundation
import TestDesign
import Testing

private struct Order: Hashable, Sendable {
    let isMember: Bool
    let subtotalInDollars: Decimal

    var shippingFeeInDollars: Decimal {
        isMember || subtotalInDollars >= 30 ? 0 : 5
    }
}

struct ShippingFeeTests {
    @Test
    func shippingFeesCoverBothSidesOfTheThreshold() {
        let columns = RuleColumns {
            RuleColumn("Member", values: [true, false])
            RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
        }
        let rows: [RuleRow<Decimal, Bool, Bool>] = [
            .init(.value(true), .any, action: 0),
            .init(false, true, action: 0),
            .otherwise(5)
        ]
        let ruleTable = RuleTable(
            columns: columns, rows: rows,
            perform: Order.init, expect: \.shippingFeeInDollars
        )
        #verifyRules(ruleTable)
    }
}
```

In a rule array, use `.value(...)` for exact matches in a row that also contains `.any`. The first rule uses `.value(true), .any` to match members at both subtotals. A row with only exact matches can use plain values. In the second rule, `true` in the subtotal column selects the value passed to `yes:`, so `perform:` receives $30. `.otherwise(5)` supplies the fee for the remaining combination.

`Order.init` receives the representative inputs in column order, a `Bool` and a `Decimal`. The `expect:` key path reads the shipping fee from the resulting order. The table compares that fee with the matching row's expected fee using `==`. A mismatch reports both fees.

If a method on an existing instance takes those two arguments and returns the fee, pass it directly as `perform: policy.shippingFeeInDollars`. The default comparison checks the returned fee against the row's outcome using `==`.

`#verifyRules(ruleTable)` validates the rules, then records a Swift Testing expectation for each feasible combination. A failed comparison or thrown error identifies the case, and the remaining combinations still run.

## Pass an operator

A two-column table can pass its inputs directly to a binary operator. Here `>=` checks whether the available seats cover the request. Equality accepts a booking for the last seat.

```swift
@Test
func bookingsFitTheAvailableSeats() {
    let columns = RuleColumns {
        RuleColumn("Available seats", values: [1, 2])
        RuleColumn("Requested seats", values: [1, 2])
    }
    let table = RuleTable(
        columns: columns,
        rows: [.init(1, 2, action: false), .otherwise(true)],
        perform: >=
    )
    #verifyRules(table)
}
```

## Compare with a tolerance

Suppose a square's side length is specified to the nearest centimeter. Pass `sqrt` to compute the length in meters and use `expect:` to accept a difference of up to half a centimeter.

```swift
@Test
func sideLengthsMatchToTheNearestCentimeter() {
    let columns = RuleColumns(RuleColumn("Area in square meters", values: [2.0, 9.0]))
    let table = RuleTable(
        columns: columns,
        rows: [.init(2.0, action: 1.41), .init(9.0, action: 3.00)],
        perform: sqrt,
        expect: { actual, expected in abs(actual - expected) <= 0.005 }
    )
    #verifyRules(table)
}
```

## Check a property of an asynchronous result

Pass an async method to ``RuleTable`` and call `await #verifyRules(table)`. The catalog returns titles, and the rows specify how many should match. The table awaits each search and compares the array's `count` before starting the next search.

```swift
private actor BookCatalog {
    let titles = ["Swift Basics", "Swift Testing", "SQL Basics"]

    func search(prefix: String) async -> [String] {
        titles.filter { $0.hasPrefix(prefix) }
    }
}

@Test
func catalogSearchReturnsTheExpectedNumberOfTitles() async {
    let catalog = BookCatalog()
    let columns = RuleColumns(RuleColumn("Title prefix", values: ["Swift", "SQL", "Rust"]))
    let table = RuleTable(
        columns: columns,
        rows: [.init("Swift", action: 2), .init("SQL", action: 1), .otherwise(0)],
        perform: catalog.search, expect: \.count
    )
    await #verifyRules(table)
}
```

## Pass a column array

When the column values and representative inputs share the same types, pass a Swift array directly. Here both columns describe yes/no answers, so the operation receives a `[Bool]` in column order. A ``RuleArrayRow`` supplies an array of matches, and validation checks its width before the first case.

```swift
@Test
func eitherConditionQualifiesForFreeShipping() {
    let ruleTable = RuleTable(
        columns: ["Member", "Meets free shipping threshold"].map {
            RuleColumn($0, values: [true, false])
        },
        rows: [
            .init([true, .any], action: 0),
            .init([false, true], action: 0),
            .otherwise(5)
        ]
    ) { answers in
        answers.contains(true) ? 0 : 5
    }
    #verifyRules(ruleTable)
}
```

## Classify existing inputs

If you already have orders, create a ``DecisionTable`` and use a ``DecisionCondition`` for each property or predicate that determines the fee. This test uses the same rules to check four orders in the order supplied.

```swift
@Test
func eachOrderReceivesTheFeeForItsMatchingRule() {
    let table = DecisionTable<Order, Decimal>(
        DecisionCondition("Member", \Order.isMember),
        DecisionCondition("Subtotal of at least $30", isSatisfiedBy: { $0.subtotalInDollars >= 30 })
    ) {
        RuleRow(true, .any, action: 0)
        RuleRow(false, true, action: 0)
        RuleRow.otherwise(5)
    }

    let orders = [
        Order(isMember: false, subtotalInDollars: 1),
        Order(isMember: false, subtotalInDollars: 29.99),
        Order(isMember: false, subtotalInDollars: 30),
        Order(isMember: true, subtotalInDollars: 29.99)
    ]
    let ruleTable = RuleTable(table, inputs: orders, perform: \.shippingFeeInDollars)
    #verifyRules(ruleTable)
}
```

The macro compares each order's shipping fee with the outcome of its matching rule. Provide at least one input for each rule that supplies an outcome for a feasible combination. One member order covers the first rule. The two distinct nonmember orders below the threshold both exercise the fallback. Duplicate inputs and inputs that match an infeasible rule cause validation to fail before calculating any fees.

## Diagnose gaps and overlaps

`#verifyRules` validates the table before running any cases. To check the rules before you have test inputs, call ``DecisionTable/validate()`` directly.

- Omit the fallback when the policy has no default outcome. If a combination is missing a rule, ``TestDesignError`` identifies the condition values. If several explicit rules match, the error identifies the overlapping rules.
- Document an impossible combination with `infeasibleBecause:` and explain what prevents it. When generating cases from columns, the verifier skips that combination.
- For a possible combination whose outcome is still open, use `unresolvedBecause:` and supply the question that needs an answer. Validation throws an error containing that question.
