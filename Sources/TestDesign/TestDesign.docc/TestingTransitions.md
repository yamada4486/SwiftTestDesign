# Testing state transitions

Apply events to the same instance and check its state or return value immediately after each operation.

## Choose a starting state and a sequence of events

A copier ignores the copy button while powered off and starts copying when idle. After a user stops a job, the copier should accept another one. The following sequence exercises all three behaviors.

| Starting state | Event | Expected state |
| --- | --- | --- |
| Off | Press Copy | Off |
| Off | Turn power on | Idle |
| Idle | Press Copy | Copying |
| Copying | Press Stop | Idle |
| Idle | Press Copy | Copying |

Represent each row as an ``Event`` and pass the events to ``verifyTransitions(_:)`` in order. This example uses a copier with three states.

```swift
import TestDesign
import Testing

@Test
func copierRequiresPowerAndCanRestartAfterStopping() throws {
    var copier = Copier()
    try #require(copier.state == .off)

    try verifyTransitions {
        Event { copier.handle(.pressCopy) } expect: { try #require(copier.state == .off) }
        Event { copier.handle(.powerOn) } expect: { try #require(copier.state == .idle) }
        Event { copier.handle(.pressCopy) } expect: { try #require(copier.state == .copying) }
        Event { copier.handle(.pressStop) } expect: { try #require(copier.state == .idle) }
        Event { copier.handle(.pressCopy) } expect: { try #require(copier.state == .copying) }
    }
}

private struct Copier {
    private(set) var state = State.off

    mutating func handle(_ event: Event) {
        switch (state, event) {
        case (.off, .powerOn): state = .idle
        case (.idle, .pressCopy): state = .copying
        case (.copying, .pressStop): state = .idle
        default: break
        }
    }
}

extension Copier {
    enum State { case off, idle, copying }
    enum Event { case powerOn, pressCopy, pressStop }
}
```

Each sequence contains at least one event. For each event, `verifyTransitions` runs the operation and then its assertions before moving to the next event. If an operation returns a value, `expect:` can take that value as its argument. An event that keeps the copier in its current state can also check whether the copier issued a notification or reported an error.

Here the expected state of one row is the starting state of the next. A failed `try #require` throws and stops the sequence at the first unexpected state. Use `#expect` when you want to record an issue and continue with the remaining events. Any error thrown by an operation or assertion propagates to the caller.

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
