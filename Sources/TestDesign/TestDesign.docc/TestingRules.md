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

private struct Order {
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

Keep the same `Order` and declare a type conforming to ``RuleTable``. Declare one ``RuleColumn`` per condition in `columns`. Each explicit ``RuleRow`` specifies one cell per column, in declaration order, and the expected fee for matching orders. Swift checks the number and types of the cells at compile time.

```swift
import TestDesign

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

Use `values:` to match one exact combination. With `valuesMatching:`, supply a ``RuleMatch`` for each column. Use `.value(...)` for an exact match and `.any` to match every declared value in that column. The first row accepts either subtotal for members. The last row accepts both membership statuses and both subtotals, covering all four international express orders.

Boolean, numeric, and string literals can also express exact matches directly. For a table with a membership flag and a book count, `RuleRow(valuesMatching: true, RuleMatch.any, action: 0)` covers members with any number of books. In Swift 6.4, qualify the other matches in the same argument list as `RuleMatch.any` or `RuleMatch.value(...)` to help Swift infer the literal types. For a stored Boolean, use `.value(isMember)`.

For an optional column, use `nil` with `values:` or `.value(nil)` with `valuesMatching:` to match only the missing value. A wildcard matches every declared value, including `nil`.

`Fields` defaults to the input type of `perform`. Declare it explicitly when a column maps a value to a different input type. Here the last column maps `true` and `false` to representative `Decimal` amounts of $30 and $29.99. Its type in `Fields` stays `Bool` even when a row uses `.any`.

The row builder accepts individual rules, collections of rules, and `for` loops in declaration order. To group the domestic shipping rules in a separate property, declare `@RuleTableRowBuilder<Self> var domesticRows: some RuleRows` on the table. Include `domesticRows` on its own line in `rows` alongside the international shipping rules.

Verification checks coverage and overlaps before creating any orders. It then calls `perform` and `expect` for each of the 16 cases. Here `expect` compares an order's fee with the amount in its row. A failed comparison or thrown error reports the case at the macro invocation and verification continues with the next case.

### Shorten repeated enum matches

If several rows repeat the same enum matches, you can give them names in a constrained extension of ``RuleMatch``.

```swift
private extension RuleMatch where Value == Destination {
    static var domestic: Self { .value(.domestic) }
    static var international: Self { .value(.international) }
}
```

With this extension in the test file, the last row can read `RuleRow(valuesMatching: .international, .value(.express), .any, .any, action: 25)`.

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
        RuleRow(values: 1, 2, action: false)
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
        RuleRow(values: 2.0, action: 1.41)
        RuleRow(values: 9.0, action: 3.00)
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
        RuleRow(values: "Swift", action: 2)
        RuleRow(values: "SQL", action: 1)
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

## Diagnose gaps and overlaps

`await #verifyRules(table)` validates the table before running any cases. To check the declarations on their own, call ``RuleTable/validate()``. For example, `try ShippingFeeTable().validate()` checks all 16 combinations without calling `perform` or `expect`. Invalid declarations throw a ``TestDesignError``.

You can use either `values:` or `valuesMatching:` with `action:`, `infeasibleBecause:`, and `unresolvedBecause:`.

- Omit the fallback when the policy has no default outcome. If a combination is missing a rule, ``TestDesignError`` identifies the condition values. If several explicit rules match, the error identifies the overlapping rules.
- Document an impossible combination with `infeasibleBecause:` and explain what prevents it. When generating cases from columns, the verifier skips that combination.
- For a possible combination whose outcome is still open, use `unresolvedBecause:` and supply the question that needs an answer. Validation throws an error containing that question.
