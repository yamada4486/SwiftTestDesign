import TestDesign
import Testing

struct PlaylistPollTests {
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

    @Test
    func nominationsCloseAsSoonAsTwoDistinctTracksQualify() throws {
        var poll = PlaylistPoll()
        poll.nominate("Drift")

        try verifyTransitions {
            Event { poll.nominate("Drift") } expect: { try #require(poll.state == .nominating) }
            Event { poll.nominate("Beacon") } expect: { try #require(poll.state == .voting) }
            Event { poll.nominate("Violet") } expect: { try #require(poll.state == .voting) }
            Event { poll.vote(for: "Violet", by: "Jo") } expect: { try #require(poll.votes(for: "Violet") == 0) }
            Event { poll.vote(for: "Beacon", by: "Jo") } expect: { try #require(poll.votes(for: "Beacon") == 1) }
        }
    }

    @Test(arguments: ["Drift", "Beacon"])
    func countsOneBallotPerListenerUntilOneTrackWins(_ winner: String) throws {
        let other = winner == "Drift" ? "Beacon" : "Drift"
        var poll = PlaylistPoll()
        poll.nominate("Drift")
        poll.nominate("Beacon")

        try verifyTransitions {
            Event { poll.vote(for: other, by: "Lee") } expect: { try #require(poll.votes(for: other) == 1) }
            Event { poll.vote(for: winner, by: "Lee") } expect: { try #require(poll.votes(for: winner) == 0) }
            Event { poll.vote(for: winner, by: "Jo") } expect: { try #require(poll.votes(for: winner) == 1) }
            Event { poll.vote(for: winner, by: "Ali") } expect: { try #require(poll.state == .voting) }
            Event { poll.vote(for: winner, by: "Bo") } expect: { try #require(poll.state == .selected(winner)) }
            Event { poll.vote(for: other, by: "Ash") } expect: {
                #expect(poll.votes(for: other) == 1)
                #expect(poll.state == .selected(winner))
            }
        }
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
