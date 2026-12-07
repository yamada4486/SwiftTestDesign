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

Keep the same `Order` and declare a type conforming to ``RuleTable``. Its `columns` supply the inputs to try. Its `rows` give the expected fee for each matching order.

```swift
import TestDesign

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

    func perform(_ inputs: (Destination, Service, Bool, Decimal)) -> Order {
        let (destination, service, isMember, subtotal) = inputs
        return Order(destination: destination, service: service, isMember: isMember, subtotalInDollars: subtotal)
    }

    func expect(_ order: Order, _ expected: Decimal) -> Bool {
        order.shippingFeeInDollars == expected
    }
}

@Test
func ordersHaveTheExpectedShippingFees() async {
    await #verifyRules(ShippingFeeTable())
}
```

`Fields` defaults to the input type of `perform`. Declare it explicitly when a column maps a row value to a different input type or accepts wildcards. Here the last column accepts `true`, `false`, and `.any` in rows and passes a representative `Decimal` to `perform`. A true match selects the `yes:` value ($30). The last row covers all four international express orders.

The row builder accepts one rule per line, a previously defined array of rules, or a `for` loop. For an optional column, `nil` matches the missing value. In a wildcard-enabled optional column, use `.value(nil)` for an exact match and `.any` for every declared value, including `nil`.

Verification checks coverage and overlaps before creating any orders. It then calls `perform` and `expect` for each of the 16 cases. Here `expect` compares an order's fee with the amount in its row. A failed comparison or thrown error reports the case at the macro invocation and verification continues with the next case.

### Return the shipping fee directly

When `perform` returns the same `Equatable` type as the row's `action:` value, you can omit `expect`. In `ShippingFeeTable`, replace the two methods with the following one. It returns the fee as a `Decimal`, so the default comparison checks it against the expected fee using `==`.

```swift
func perform(_ inputs: (Destination, Service, Bool, Decimal)) -> Decimal {
    let (destination, service, isMember, subtotal) = inputs
    let order = Order(
        destination: destination, service: service, isMember: isMember, subtotalInDollars: subtotal
    )
    return order.shippingFeeInDollars
}
```

## Use a binary operator

A two-column table passes one tuple to `perform`. Here `>=` checks whether the available seats cover the request. Equality accepts a booking for the last seat. All columns pass their values directly, so the input tuple also supplies the row cell types.

```swift
private struct BookingTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Available seats", values: [1, 2])
        RuleColumn("Requested seats", values: [1, 2])
    }

    var rows: some RuleRows {
        RuleRow(1, 2, action: false)
        RuleRow.otherwise(true)
    }

    func perform(_ seats: (Int, Int)) -> Bool {
        let (available, requested) = seats
        return available >= requested
    }
}

@Test
func bookingsFitTheAvailableSeats() async {
    await #verifyRules(BookingTable())
}
```

## Compare with a tolerance

Suppose a square's side length is specified to the nearest centimeter. Implement `expect` to accept a difference of up to half a centimeter.

```swift
private struct SideLengthTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Area in square meters", values: [2.0, 9.0])
    }

    var rows: some RuleRows {
        RuleRow(2.0, action: 1.41)
        RuleRow(9.0, action: 3.00)
    }

    func perform(_ area: Double) -> Double {
        sqrt(area)
    }

    func expect(_ actual: Double, _ expected: Double) -> Bool {
        abs(actual - expected) <= 0.005
    }
}

@Test
func sideLengthsMatchToTheNearestCentimeter() async {
    await #verifyRules(SideLengthTable())
}
```

## Check a property of an asynchronous result

Both `perform` and `expect` may be synchronous, asynchronous, or throwing. Always call `await #verifyRules(table)`. This table awaits each search and compares the result's count before starting the next search.

```swift
private actor BookCatalog {
    let titles = ["Swift Basics", "Swift Testing", "SQL Basics"]

    func search(prefix: String) -> [String] {
        titles.filter { $0.hasPrefix(prefix) }
    }
}

private struct CatalogSearchTable: RuleTable {
    let catalog = BookCatalog()

    var columns: some RuleColumns {
        RuleColumn("Title prefix", values: ["Swift", "SQL", "Rust"])
    }

    var rows: some RuleRows {
        RuleRow("Swift", action: 2)
        RuleRow("SQL", action: 1)
        RuleRow.otherwise(0)
    }

    func perform(_ prefix: String) async -> [String] {
        await catalog.search(prefix: prefix)
    }

    func expect(_ titles: [String], _ expected: Int) -> Bool {
        titles.count == expected
    }
}

@Test
func catalogSearchReturnsTheExpectedNumberOfTitles() async {
    await #verifyRules(CatalogSearchTable())
}
```

## Supply columns as an array

Use an array of ``RuleColumn`` values when the number of columns comes from test data and each column has the same type. For domestic standard shipping, membership and the subtotal threshold are both yes/no questions. The operation receives the answers as a `[Bool]` in column order. Declare `Fields` as `[RuleMatch<Bool>]` and pass an array of matches to each ``RuleRow``. Verification checks the array length before running the first case. For separately declared rows, `RuleArrayRow<Bool, Int>` is a shorthand for `RuleRow<Int, [RuleMatch<Bool>]>`.

```swift
private struct FreeShippingTable: RuleTable {
    typealias Fields = [RuleMatch<Bool>]

    var columns: some RuleColumns {
        ["Member", "Meets free shipping threshold"].map {
            RuleColumn($0, values: [true, false])
        }
    }

    var rows: some RuleRows {
        RuleRow([true, .any], action: 0)
        RuleRow([false, true], action: 0)
        RuleRow.otherwise(5)
    }

    func perform(_ answers: [Bool]) -> Int {
        answers.contains(true) ? 0 : 5
    }
}

@Test
func eitherConditionQualifiesForFreeDomesticStandardShipping() async {
    await #verifyRules(FreeShippingTable())
}
```

## Classify existing inputs

If you already have orders, create a ``DecisionTable`` and use a ``DecisionCondition`` for each property or predicate that determines the fee. Call `.allowingWildcard()` on each positional condition that uses `.any`, just as you would for a ``RuleColumn``. In a table that uses named `conditionValues:` entries, use `condition.is(value)` for an exact match and `condition.any` for a wildcard.

```swift
@Test
func eachOrderReceivesTheFeeForItsMatchingRule() async {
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
    await #verifyRules(table, inputs: orders, perform: { $0.shippingFeeInDollars })
}
```

The generated test exercises all 16 representative combinations. Here the macro checks the six supplied orders, one per rule. A nonmember's $45 domestic standard order exercises the same rule as the $30 boundary case. Duplicate inputs, uncovered rules that supply an outcome, and inputs that match an infeasible rule cause validation to fail before calculating any fees.

## Diagnose gaps and overlaps

`#verifyRules` validates the table before running any cases. To check the rules before you have test inputs, call ``DecisionTable/validate()`` directly.

- Omit the fallback when the policy has no default outcome. If a combination is missing a rule, ``TestDesignError`` identifies the condition values. If several explicit rules match, the error identifies the overlapping rules.
- Document an impossible combination with `infeasibleBecause:` and explain what prevents it. When generating cases from columns, the verifier skips that combination.
- For a possible combination whose outcome is still open, use `unresolvedBecause:` and supply the question that needs an answer. Validation throws an error containing that question.
