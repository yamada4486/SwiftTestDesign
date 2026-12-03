# SwiftTestDesign

SwiftTestDesign helps you apply QA techniques such as decision table testing and state transition testing when you write tests with Swift Testing. It checks decision tables for missing or overlapping rules before running the cases. For state transition tests, it requires each event to pair an operation with an expectation and runs that expectation before the next event.

## Installation

The package requires Swift 6.4 or later. On `main`, the minimum deployment target is version 26 for iOS, macOS, Mac Catalyst, watchOS, tvOS, and visionOS. The `0.1.0` release supports iOS 17 and macOS 14, with fixed-width decision rules available from OS 26.

Add the package to the dependencies in your `Package.swift` manifest.

```swift
.package(url: "https://github.com/yamada4486/SwiftTestDesign.git", from: "0.1.0")
```

Then add the `TestDesign` product to your test target's dependencies.

```swift
.product(name: "TestDesign", package: "SwiftTestDesign")
```

## Test a shipping policy

Suppose shipping costs $5. Members get free shipping on every order, and nonmembers get free shipping on orders of $30 or more. The test checks both membership statuses at $29.99 and $30.

```swift
import Foundation
import TestDesign
import Testing

private func shippingFeeInDollars(isMember: Bool, subtotalInDollars: Decimal) -> Decimal {
    isMember || subtotalInDollars >= 30 ? 0 : 5
}

@Test
func membersAndOrdersAtOrAboveTheThresholdShipFree() throws {
    try verifyRules(
        Column("Member", values: [true, false]),
        Column("Subtotal of at least $30", yes: 30, no: 29.99)
    ) {
        Rule(true, .any, action: 0)
        Rule(false, true, action: 0)
        Otherwise(5)
    } perform: { isMember, subtotalInDollars in
        shippingFeeInDollars(isMember: isMember, subtotalInDollars: subtotalInDollars)
    } expect: { actual, expected in
        #expect(actual == expected)
    }
}
```

The first row gives members free shipping at either subtotal. The second gives nonmembers free shipping at the threshold. A nonmember with a $29.99 subtotal pays $5 for shipping. If two explicit rules match the same order, the table reports the overlap before the first assertion. [Testing decision rules](Sources/TestDesign/TestDesign.docc/TestingRules.md)

For a table with just one column, see how a song preview handles tracks lasting 29, 30, or 31 seconds with a 30-second limit. [Shipping fee test](Tests/TestDesignTests/DecisionTable/ShippingFeeTests.swift) · [Audio preview test](Tests/TestDesignTests/DecisionTable/AudioPreviewTests.swift)

## Test a sequence of operations

A shopping list starts with milk and bread. Check off milk and only bread should remain. Undo that change and both items should be back. With `verifyTransitions`, each `Event` checks the list immediately after its operation. A test that checked only the final list would also pass if neither operation did anything. [Testing state transitions](Sources/TestDesign/TestDesign.docc/TestingTransitions.md)

## Run the tests

Run the package's test suite from the repository root.

```sh
swift test
```

## License

SwiftTestDesign is available under the [MIT License](LICENSE.md).
