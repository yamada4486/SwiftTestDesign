# Testing state transitions

Apply events to the same instance and check its state or return value immediately after each operation.

## Check off an item and undo the change

A shopping list starts with milk and bread. Checking off milk leaves only bread to buy. Undoing that action puts milk back on the list.

```swift
import TestDesign
import Testing

@Test
func checkingOffMilkAndUndoingRestoresTheShoppingList() throws {
    var stillToBuy: Set<String> = ["Milk", "Bread"]

    try verifyTransitions {
        Event { stillToBuy.remove("Milk") } expect: {
            try #require(stillToBuy == ["Bread"])
        }
        Event { stillToBuy.insert("Milk") } expect: {
            #expect(stillToBuy == ["Milk", "Bread"])
        }
    }
}
```

The final list matches the starting list. A test that checks only the final state would pass even if checking off milk did nothing. Each ``Event`` checks the list immediately after its operation. If the first `try #require` fails, ``verifyTransitions(_:)`` stops before the undo.

A sequence needs at least one event. If an operation returns a value, its `expect:` closure can check that value directly. An error thrown by either closure stops the sequence and propagates to the caller.

## Await an operation or assertion

Use an ``AsyncEvent`` for an operation or assertion that can suspend, and call ``verifyTransitions(isolation:_:)`` with `try await`. This example checks that a finished stream delivers its buffered value and then signals the end of iteration.

```swift
import TestDesign
import Testing

@Test
func finishedStreamDeliversItsBufferedValueBeforeEnding() async throws {
    let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
    continuation.yield(42)
    continuation.finish()
    var iterator = stream.makeAsyncIterator()

    try await verifyTransitions {
        AsyncEvent { await iterator.next() } expect: { value in
            #expect(value == 42)
        }
        AsyncEvent { await iterator.next() } expect: { value in
            #expect(value == nil)
        }
    }
}
```

You can include synchronous ``Event`` values in the same sequence. Each operation and its assertions finish before the next event starts, so successive events can share the same iterator or test fixture.
