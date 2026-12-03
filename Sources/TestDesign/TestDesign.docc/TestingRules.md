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

Give each ``Column`` a name and representative values. Write each ``Rule`` in the same order as the columns, and use its action to specify the expected fee. The Swift examples use `Decimal` for dollar amounts.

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

@Test
func shippingFeesCoverBothSidesOfTheThreshold() throws {
    try verifyRules(
        Column("Member", values: [true, false]),
        Column("Subtotal of at least $30", yes: 30, no: 29.99)
    ) {
        Rule(true, .any, action: 0)
        Rule(false, true, action: 0)
        Otherwise(5)
    } perform: { isMember, subtotalInDollars in
        Order(isMember: isMember, subtotalInDollars: subtotalInDollars).shippingFeeInDollars
    } expect: { actual, expected in
        #expect(actual == expected)
    }
}
```

In the first rule, `.any` matches both subtotals for members. In the second rule, `true` in the subtotal column selects the value passed to `yes:`, so `perform:` receives $30. ``Otherwise`` supplies the fee for the remaining combination.

``verifyRules(_:rules:perform:expect:)`` runs all four combinations. For each one, it passes the result of `perform:` and the expected outcome to `expect:`. To check side effects such as a mock's call count, create a fresh subject and mock inside `perform:` and return the observations together.

## Classify existing inputs

If you already have orders, create a ``DecisionTable`` and use a ``Condition`` for each property or predicate that determines the fee. This test uses the same rules to check four orders in the order supplied.

```swift
@Test
func eachOrderReceivesTheFeeForItsMatchingRule() throws {
    let table = DecisionTable<Order, Decimal>(
        Condition("Member", \Order.isMember),
        Condition("Subtotal of at least $30", isSatisfiedBy: { $0.subtotalInDollars >= 30 })
    ) {
        Rule(true, .any, action: 0)
        Rule(false, true, action: 0)
        Otherwise(5)
    }

    let orders = [
        Order(isMember: false, subtotalInDollars: 1),
        Order(isMember: false, subtotalInDollars: 29.99),
        Order(isMember: false, subtotalInDollars: 30),
        Order(isMember: true, subtotalInDollars: 29.99)
    ]
    try verifyRules(table, inputs: orders) { order, expected in
        #expect(order.shippingFeeInDollars == expected)
    }
}
```

``verifyRules(_:inputs:expect:)`` passes each order and its expected fee to the assertion. Provide at least one input for each rule that supplies an outcome for a feasible combination. One member order covers the first rule. The two distinct nonmember orders below the threshold both exercise the fallback. Duplicate inputs and inputs that match an infeasible rule cause validation to fail before the first assertion.

## Diagnose gaps and overlaps

`verifyRules` validates the table before running any cases. To check the rules before you have test inputs, call ``DecisionTable/validate()`` directly.

- Omit `Otherwise` when the policy has no default outcome. If a combination is missing a rule, ``TestDesignError`` identifies the condition values. If several explicit rules match, the error identifies the overlapping rules.
- Document an impossible combination with `infeasibleBecause:` and explain what prevents it. When generating cases from columns, the verifier skips that combination.
- For a possible combination whose outcome is still open, use `unresolvedBecause:` and supply the question that needs an answer. Validation throws an error containing that question.

For asynchronous operations or assertions, call `try await verifyRules`. Each assertion finishes before the next case starts. A failed `#expect` records an issue and execution continues. If `perform:` or `expect:` throws, verification stops and the error propagates to the caller.
