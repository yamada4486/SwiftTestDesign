# Testing state transitions

Apply events to the same instance and check its state or return value immediately after each operation.

## Trace a playlist vote from nomination to selection

Listeners nominate two different tracks for the next spot on a shared playlist. Voting opens when the second track joins the ballot. Each listener can vote once, and the first track to receive three votes wins. Jo tries to vote before the ballot opens, then tries again after the second nomination.

| Starting state | Event | What to check |
| --- | --- | --- |
| Nominating | Nominate Drift | Still nominating |
| Nominating | Jo votes for Drift | Drift has zero votes |
| Nominating | Nominate Beacon | Voting opens |
| Voting | Jo votes for Drift | Drift has one vote |
| Voting | Ali votes for Drift | Voting stays open |
| Voting | Bo votes for Drift | Drift is selected |

Use one ``Event`` for each row. The early vote and Jo’s later vote use the same listener and track, so the pair checks that an early attempt neither counts nor uses up a ballot.

```swift
import TestDesign
import Testing

@Test
func aTrackNeedsThreeVotesAfterNominationsClose() throws {
    var poll = PlaylistPoll()
    try #require(poll.state == .nominating)

    try verifyTransitions {
        Event { poll.nominate("Drift") } expect: { try #require(poll.state == .nominating) }
        Event { poll.vote(for: "Drift", by: "Jo") } expect: { try #require(poll.votes(for: "Drift") == 0) }
        Event { poll.nominate("Beacon") } expect: { try #require(poll.state == .voting) }
        Event { poll.vote(for: "Drift", by: "Jo") } expect: { try #require(poll.votes(for: "Drift") == 1) }
        Event { poll.vote(for: "Drift", by: "Ali") } expect: { try #require(poll.state == .voting) }
        Event { poll.vote(for: "Drift", by: "Bo") } expect: { try #require(poll.state == .selected("Drift")) }
    }
}

private struct PlaylistPoll {
    enum State: Equatable {
        case nominating, voting, selected(String)
    }

    private(set) var state = State.nominating
    private var nominees: Set<String> = []
    private var ballots: [String: String] = [:]

    mutating func nominate(_ track: String) {
        guard state == .nominating else { return }
        nominees.insert(track)
        if nominees.count == 2 {
            state = .voting
        }
    }

    func votes(for track: String) -> Int {
        ballots.values.count { $0 == track }
    }

    mutating func vote(for track: String, by listener: String) {
        guard state == .voting, nominees.contains(track), ballots[listener] == nil else { return }
        ballots[listener] = track
        if votes(for: track) == 3 {
            state = .selected(track)
        }
    }
}
```

Pass at least one event to ``verifyTransitions(_:)``. It runs each operation and its assertions before starting the next event. When the operation returns a value, the `expect:` closure can accept that value as its argument.

Use `try #require` when the next step depends on the current observation. It throws on failure, so a premature selection stops this sequence at the vote that caused it. Use `#expect` when later checks can still run. Any error thrown by the operation or its assertions propagates to the caller.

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
