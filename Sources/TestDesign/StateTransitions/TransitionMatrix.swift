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
    let initialStateID: StateID
    private let events: [EventID]
    private let rules: [TransitionEvent<EventID, StateID>]

    init(_ table: Table) {
        states = table.values.observing(Array(table.states))
        initialStateID = table.initialStateID
        events = Array(EventID.allCases)
        rules = Array(table.events)
    }

    private func validatedRuleIndices() throws -> [StateID: [EventID: Int]] {
        let stateIDs = states.stateIDs
        let stateDomain = try validatedDomain(stateIDs, named: "StateID")
        try states.validate(stateDomain)
        guard stateDomain.contains(initialStateID) else {
            throw TestDesignError("Initial state '\(initialStateID)' is outside the state domain.")
        }
        let eventDomain = try validatedDomain(events, named: "EventID")

        var ruleIndices: [StateID: [EventID: Int]] = [:]
        for (index, rule) in rules.enumerated() {
            guard eventDomain.contains(rule.id) else {
                throw TestDesignError("Transition R\(index + 1) refers to an undeclared event '\(rule.id)'.")
            }
            guard stateDomain.contains(rule.destination) else {
                throw TestDesignError("Transition R\(index + 1) refers to an undeclared destination '\(rule.destination)'.")
            }
            let sources: [StateID]
            switch rule.source {
            case .any:
                sources = stateIDs
            case let .value(source):
                guard stateDomain.contains(source) else {
                    throw TestDesignError("Transition R\(index + 1) refers to an undeclared source '\(source)'.")
                }
                sources = [source]
            }
            for source in sources {
                if let previous = ruleIndices[source, default: [:]].updateValue(index, forKey: rule.id) {
                    throw TestDesignError("Transitions R\(previous + 1) and R\(index + 1) both match state '\(source)' and event '\(rule.id)'.")
                }
            }
        }
        return ruleIndices
    }

    private func validatedDomain<Value: Hashable>(_ cases: [Value], named name: String) throws -> Set<Value> {
        guard !cases.isEmpty else {
            throw TestDesignError("\(name).allCases must contain at least one value.")
        }
        var domain = Set<Value>()
        for value in cases {
            guard value == value else {
                throw TestDesignError("Value '\(value)' in \(name).allCases does not compare equal to itself.")
            }
            guard domain.insert(value).inserted else {
                throw TestDesignError("Value '\(value)' appears more than once in \(name).allCases.")
            }
        }
        return domain
    }

    func verificationPlan() throws -> some Sequence<(cell: Row, preparation: [Row])> {
        let ruleIndices = try validatedRuleIndices()
        let stateIDs = states.stateIDs
        func rows(from source: StateID) -> some Sequence<Row> {
            events.lazy.map { event in
                let destination = ruleIndices[source]?[event].map { rules[$0].destination } ?? source
                return (source: source, event: event, destination: destination)
            }
        }

        // Breadth-first discovery keeps one incoming step on a shortest path to each state.
        var predecessors: [StateID: Row] = [:]
        var queue = [initialStateID]
        var next = 0
        while next < queue.count {
            let source = queue[next]
            next += 1
            for row in rows(from: source) where row.destination != initialStateID && predecessors[row.destination] == nil {
                predecessors[row.destination] = row
                queue.append(row.destination)
            }
        }

        for state in stateIDs where state != initialStateID && predecessors[state] == nil {
            throw TestDesignError("State '\(state)' is unreachable from the initial state '\(initialStateID)'.")
        }
        return stateIDs.lazy.flatMap { source in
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
