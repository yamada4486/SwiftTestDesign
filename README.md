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

Suppose shipping costs 500 yen unless the customer is a member or the order subtotal is at least 3,000 yen. This test checks four orders by pairing each membership status with subtotals just below and exactly at the threshold.

```swift
import TestDesign
import Testing

private func shippingFee(isMember: Bool, subtotal: Int) -> Int {
    isMember || subtotal >= 3_000 ? 0 : 500
}

@Test
func membersAndOrdersAtOrAboveTheThresholdShipFree() throws {
    try verifyRules(
        Column("Member", values: [true, false]),
        Column("Subtotal of at least 3,000 yen", yes: 3_000, no: 2_999)
    ) {
        Rule(true, .any, action: 0)
        Rule(false, true, action: 0)
        Otherwise(500)
    } perform: { isMember, subtotal in
        shippingFee(isMember: isMember, subtotal: subtotal)
    } expect: { actual, expected in
        #expect(actual == expected)
    }
}
```

The first row gives members free shipping at either subtotal. The second gives nonmembers free shipping at the threshold. The remaining order gets the 500-yen fee. If two explicit rules match the same order, the table reports the overlap before the first assertion. [Testing decision rules](Sources/TestDesign/TestDesign.docc/TestingRules.md)

## Test a sequence of operations

With `verifyTransitions`, each `Event` pairs an operation with an assertion about its result or the state it leaves behind. For example, a copier should ignore the copy button while powered off, start copying once powered on, and accept another job after you stop it. The guide walks through that sequence and shows how to await operations with `AsyncEvent`. [Testing state transitions](Sources/TestDesign/TestDesign.docc/TestingTransitions.md)

## Run the tests

Run the package's test suite from the repository root.

```sh
swift test
```

## License

SwiftTestDesign is available under the [MIT License](LICENSE.md).
