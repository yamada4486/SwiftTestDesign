# Testing decision rules

Test a shipping policy with one Swift Testing method per combination, then express the same expectations in a single decision table.

## Write one test per combination

For domestic standard shipping, members ship free. Nonmembers pay $5 below $30 and ship free from $30. Domestic express costs $10, international standard costs $15, and international express costs $25 regardless of membership or subtotal.

Choose $29.99 and $30 to check either side of the free-shipping threshold. Two destinations, two services, two membership statuses, and two subtotals give 16 combinations. This Swift Testing suite checks each combination in its own method.

```swift
import Foundation
import Testing

private enum Destination: CaseIterable, Sendable {
    case domestic, international
}

private enum Service: CaseIterable, Sendable {
    case standard, express
}

private struct Order: Hashable, Sendable {
    let destination: Destination
    let service: Service
    let isMember: Bool
    let subtotalInDollars: Decimal

    var shippingFeeInDollars: Decimal {
        switch (destination, service) {
        case (.domestic, .standard): isMember || subtotalInDollars >= 30 ? 0 : 5
        case (.domestic, .express): 10
        case (.international, .standard): 15
        case (.international, .express): 25
        }
    }
}

struct ShippingFeeTests {
    @Test
    func memberGetsFreeDomesticStandardBelowThreshold() {
        let order = Order(destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 0)
    }

    @Test
    func memberGetsFreeDomesticStandardAtThreshold() {
        let order = Order(destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 0)
    }

    @Test
    func nonmemberPaysFiveForDomesticStandardBelowThreshold() {
        let order = Order(destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 5)
    }

    @Test
    func nonmemberGetsFreeDomesticStandardAtThreshold() {
        let order = Order(destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 0)
    }

    @Test
    func memberPaysTenForDomesticExpressBelowThreshold() {
        let order = Order(destination: .domestic, service: .express, isMember: true, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 10)
    }

    @Test
    func memberPaysTenForDomesticExpressAtThreshold() {
        let order = Order(destination: .domestic, service: .express, isMember: true, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 10)
    }

    @Test
    func nonmemberPaysTenForDomesticExpressBelowThreshold() {
        let order = Order(destination: .domestic, service: .express, isMember: false, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 10)
    }

    @Test
    func nonmemberPaysTenForDomesticExpressAtThreshold() {
        let order = Order(destination: .domestic, service: .express, isMember: false, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 10)
    }

    @Test
    func memberPaysFifteenForInternationalStandardBelowThreshold() {
        let order = Order(destination: .international, service: .standard, isMember: true, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 15)
    }

    @Test
    func memberPaysFifteenForInternationalStandardAtThreshold() {
        let order = Order(destination: .international, service: .standard, isMember: true, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 15)
    }

    @Test
    func nonmemberPaysFifteenForInternationalStandardBelowThreshold() {
        let order = Order(destination: .international, service: .standard, isMember: false, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 15)
    }

    @Test
    func nonmemberPaysFifteenForInternationalStandardAtThreshold() {
        let order = Order(destination: .international, service: .standard, isMember: false, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 15)
    }

    @Test
    func memberPaysTwentyFiveForInternationalExpressBelowThreshold() {
        let order = Order(destination: .international, service: .express, isMember: true, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 25)
    }

    @Test
    func memberPaysTwentyFiveForInternationalExpressAtThreshold() {
        let order = Order(destination: .international, service: .express, isMember: true, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 25)
    }

    @Test
    func nonmemberPaysTwentyFiveForInternationalExpressBelowThreshold() {
        let order = Order(destination: .international, service: .express, isMember: false, subtotalInDollars: 29.99)
        #expect(order.shippingFeeInDollars == 25)
    }

    @Test
    func nonmemberPaysTwentyFiveForInternationalExpressAtThreshold() {
        let order = Order(destination: .international, service: .express, isMember: false, subtotalInDollars: 30)
        #expect(order.shippingFeeInDollars == 25)
    }
}
```

## Test all 16 combinations with RuleTable

The four international express methods all expect $25. One row can cover all four by accepting either membership status and either subtotal. Grouping the 16 methods this way gives six rules.

| Destination | Service | Member | Subtotal of at least $30 | Expected shipping fee | Combinations |
| --- | --- | --- | --- | --- | ---: |
| Domestic | Standard | Yes | Either | $0 | 2 |
| Domestic | Standard | No | Yes | $0 | 1 |
| Domestic | Standard | No | No | $5 | 1 |
| Domestic | Express | Either | Either | $10 | 4 |
| International | Standard | Either | Either | $15 | 4 |
| International | Express | Either | Either | $25 | 4 |

Keep the same `Order` and declare the six rules in the `rows:` closure of ``RuleTable``. Each ``RuleColumn`` supplies the inputs to try, and each ``RuleRow`` supplies the expected fee for the orders it matches.

```swift
import TestDesign

struct ShippingFeeRuleTests {
    @Test
    func ordersHaveTheExpectedShippingFees() {
        let columns = RuleColumns {
            RuleColumn("Destination", values: Destination.allCases)
            RuleColumn("Service", values: Service.allCases)
            RuleColumn("Member", values: [true, false]).allowingWildcard()
            RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99).allowingWildcard()
        }
        let ruleTable = RuleTable(
            columns: columns,
            rows: {
                RuleRow(.domestic, .standard, true, .any, action: 0)
                RuleRow(.domestic, .standard, false, true, action: 0)
                RuleRow(.domestic, .standard, false, false, action: 5)
                RuleRow(.domestic, .express, .any, .any, action: 10)
                RuleRow(.international, .standard, .any, .any, action: 15)
                RuleRow(.international, .express, .any, .any, action: 25)
            },
            perform: Order.init, expect: \.shippingFeeInDollars
        )
        #verifyRules(ruleTable)
    }
}
```

The row builder infers each cell’s type from its column. The destination and service columns take enum cases directly. Calling `.allowingWildcard()` on the two Boolean columns lets each row supply `true`, `false`, or `.any` in those positions. The last row covers all four international express orders. To reuse an array of rules, pass it to `rows:`.

For an optional column, `nil` selects the missing value. If you mark that column with `.allowingWildcard()`, use `.value(nil)` to select the missing value and `.any` to accept every declared value, including `nil`.

`Order.init` receives the destination, service, membership status, and representative subtotal in column order. A `true` in the subtotal column selects the `yes:` value ($30). The `expect:` key path reads the fee from the order, which the table compares with the matching row’s expected fee using `==`. If a method takes those four inputs and returns the fee directly, pass it as `perform:` and use the default comparison.

`#verifyRules(ruleTable)` checks that every combination matches exactly one of the six rows before creating any orders. It then records 16 Swift Testing expectations. A failed comparison reports the case and both fees, and the remaining combinations still run.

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

When the column values and representative inputs share the same types, pass a Swift array directly. For domestic standard shipping, only membership and the subtotal threshold affect the fee. These two columns use yes/no answers, so the operation receives a `[Bool]` in column order. Each cell in a ``RuleArrayRow`` already accepts a ``RuleMatch``, so these columns can use `.any` directly. Validation checks the row width before the first case.

```swift
@Test
func eitherConditionQualifiesForFreeDomesticStandardShipping() {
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

If you already have orders, create a ``DecisionTable`` and use a ``DecisionCondition`` for each property or predicate that determines the fee. Call `.allowingWildcard()` on each positional condition that uses `.any`, just as you would for a ``RuleColumn``. In a table that uses named `conditionValues:` entries, use `condition.is(value)` for an exact match and `condition.any` for a wildcard.

```swift
@Test
func eachOrderReceivesTheFeeForItsMatchingRule() {
    let table = DecisionTable<Order, Decimal>(
        DecisionCondition("Destination", \Order.destination),
        DecisionCondition("Service", \Order.service),
        DecisionCondition("Member", \Order.isMember).allowingWildcard(),
        DecisionCondition("Subtotal of at least $30", isSatisfiedBy: { $0.subtotalInDollars >= 30 })
            .allowingWildcard()
    ) {
        RuleRow(.domestic, .standard, true, .any, action: 0)
        RuleRow(.domestic, .standard, false, true, action: 0)
        RuleRow(.domestic, .standard, false, false, action: 5)
        RuleRow(.domestic, .express, .any, .any, action: 10)
        RuleRow(.international, .standard, .any, .any, action: 15)
        RuleRow(.international, .express, .any, .any, action: 25)
    }

    let orders = [
        Order(destination: .domestic, service: .standard, isMember: true, subtotalInDollars: 12),
        Order(destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 45),
        Order(destination: .domestic, service: .standard, isMember: false, subtotalInDollars: 18),
        Order(destination: .domestic, service: .express, isMember: false, subtotalInDollars: 22),
        Order(destination: .international, service: .standard, isMember: false, subtotalInDollars: 37),
        Order(destination: .international, service: .express, isMember: true, subtotalInDollars: 55)
    ]
    let ruleTable = RuleTable(table, inputs: orders, perform: \.shippingFeeInDollars)
    #verifyRules(ruleTable)
}
```

The generated test exercises all 16 representative combinations. Here the macro checks the six supplied orders, one per rule. A nonmember's $45 domestic standard order exercises the same rule as the $30 boundary case. Duplicate inputs, uncovered rules that supply an outcome, and inputs that match an infeasible rule cause validation to fail before calculating any fees.

## Diagnose gaps and overlaps

`#verifyRules` validates the table before running any cases. To check the rules before you have test inputs, call ``DecisionTable/validate()`` directly.

- Omit the fallback when the policy has no default outcome. If a combination is missing a rule, ``TestDesignError`` identifies the condition values. If several explicit rules match, the error identifies the overlapping rules.
- Document an impossible combination with `infeasibleBecause:` and explain what prevents it. When generating cases from columns, the verifier skips that combination.
- For a possible combination whose outcome is still open, use `unresolvedBecause:` and supply the question that needs an answer. Validation throws an error containing that question.
