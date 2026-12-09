//
//  TransitionMatrix.swift
//  SwiftTestDesign
//

struct TransitionMatrix<Table: TransitionTable> {
    typealias Subject = Table.Subject
    typealias StateID = Table.StateID
    typealias EventID = Table.EventID
    typealias Row = (source: StateID, event: EventID, destination: StateID)

    let states: TransitionStateObservations<StateID, Subject>
    let initialState: StateID
    private let events: [EventID]
    private let rules: [TransitionEvent<EventID, StateID>]

    init(_ table: Table) {
        states = table.fields.observing(Array(table.states))
        initialState = table.initialState
        events = Array(EventID.allCases)
        rules = Array(table.events)
    }

    private func validatedRuleIndices() throws -> [StateID: [EventID: Int]] {
        try states.validate()
        let stateValues = states.stateValues
        let stateDomain = Set(stateValues)
        guard stateDomain.contains(initialState) else {
            throw TestDesignError("Initial state '\(initialState)' is outside the state domain.")
        }
        guard !events.isEmpty else {
            throw TestDesignError("A transition table must declare at least one event.")
        }
        var eventDomain = Set<EventID>()
        for event in events {
            guard event == event, eventDomain.insert(event).inserted else {
                throw TestDesignError("Event '\(event)' must appear exactly once in allCases and compare equal to itself.")
            }
        }

        var ruleIndices: [StateID: [EventID: Int]] = [:]
        for (index, rule) in rules.enumerated() {
            guard eventDomain.contains(rule.event) else {
                throw TestDesignError("Transition R\(index + 1) refers to an undeclared event '\(rule.event)'.")
            }
            guard stateDomain.contains(rule.destination) else {
                throw TestDesignError("Transition R\(index + 1) refers to an undeclared destination '\(rule.destination)'.")
            }
            let sources: [StateID]
            switch rule.source {
            case .any:
                sources = stateValues
            case let .value(source):
                guard stateDomain.contains(source) else {
                    throw TestDesignError("Transition R\(index + 1) refers to an undeclared source '\(source)'.")
                }
                sources = [source]
            }
            for source in sources {
                if let previous = ruleIndices[source, default: [:]].updateValue(index, forKey: rule.event) {
                    throw TestDesignError("Transitions R\(previous + 1) and R\(index + 1) both match state '\(source)' and event '\(rule.event)'.")
                }
            }
        }
        return ruleIndices
    }

    func verificationPlan() throws -> some Sequence<(cell: Row, preparation: [Row])> {
        let ruleIndices = try validatedRuleIndices()
        let stateValues = states.stateValues
        func rows(from source: StateID) -> some Sequence<Row> {
            events.lazy.map { event in
                let destination = ruleIndices[source]?[event].map { rules[$0].destination } ?? source
                return (source: source, event: event, destination: destination)
            }
        }

        // Breadth-first discovery keeps one incoming step on a shortest path to each state.
        var predecessors: [StateID: Row] = [:]
        var queue = [initialState]
        var next = 0
        while next < queue.count {
            let source = queue[next]
            next += 1
            for row in rows(from: source) where row.destination != initialState && predecessors[row.destination] == nil {
                predecessors[row.destination] = row
                queue.append(row.destination)
            }
        }

        for state in stateValues where state != initialState && predecessors[state] == nil {
            throw TestDesignError("State '\(state)' is unreachable from the initial state '\(initialState)'.")
        }
        return stateValues.lazy.flatMap { source in
            var path: [Row] = []
            var state = source
            while let step = predecessors[state] {
                path.append(step)
                state = step.source
            }
            path.reverse()
            return rows(from: source).lazy.map { (cell: $0, preparation: path) }
        }
    }
}
