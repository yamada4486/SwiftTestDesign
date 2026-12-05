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
        let ruleTable = RuleTable(
            columns: RuleColumns {
                RuleColumn("Member", values: [true, false])
                RuleColumn("Subtotal of at least $30", yes: 30 as Decimal, no: 29.99)
            },
            rows: [
                .init(.value(true), .any, action: 0),
                .init(false, true, action: 0),
                .otherwise(5)
            ]
        ) { member, subtotal in
            Order(isMember: member, subtotalInDollars: subtotal).shippingFeeInDollars
        }
        #verifyRules(ruleTable)
    }
}
```

In a rule array, use `.value(...)` for exact matches in a row that also contains `.any`. The first rule uses `.value(true), .any` to match members at both subtotals. A row with only exact matches can use plain values. In the second rule, `true` in the subtotal column selects the value passed to `yes:`, so `perform:` receives $30. `.otherwise(5)` supplies the fee for the remaining combination.

`#verifyRules(ruleTable)` validates the rules, then records a Swift Testing expectation for each feasible combination. Each failure identifies the inputs, expected fee, and actual fee or thrown error. The remaining combinations still run.

By default the macro compares the operation's result with the rule's outcome using `==`. If the operation returns a shipping quote, compare its fee with the rule's expected amount by passing `expect: { quote, expectedFee in quote.fee == expectedFee }` to the table initializer. This lets the actual and expected values have different types. Returning `false` or throwing records a failure for that case.

For an asynchronous operation, pass the same `columns:` and `rows:` arguments to ``AsyncRuleTable``. Call `await #verifyRules(ruleTable)` to await each result before starting the next case.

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
    let ruleTable = RuleTable(table, inputs: orders) { order in
        order.shippingFeeInDollars
    }
    #verifyRules(ruleTable)
}
```

The macro compares each order's shipping fee with the outcome of its matching rule. Provide at least one input for each rule that supplies an outcome for a feasible combination. One member order covers the first rule. The two distinct nonmember orders below the threshold both exercise the fallback. Duplicate inputs and inputs that match an infeasible rule cause validation to fail before calculating any fees.

## Diagnose gaps and overlaps

`#verifyRules` validates the table before running any cases. To check the rules before you have test inputs, call ``DecisionTable/validate()`` directly.

- Omit the fallback when the policy has no default outcome. If a combination is missing a rule, ``TestDesignError`` identifies the condition values. If several explicit rules match, the error identifies the overlapping rules.
- Document an impossible combination with `infeasibleBecause:` and explain what prevents it. When generating cases from columns, the verifier skips that combination.
- For a possible combination whose outcome is still open, use `unresolvedBecause:` and supply the question that needs an answer. Validation throws an error containing that question.
