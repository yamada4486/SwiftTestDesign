//
//  TransitionMatrix.swift
//  SwiftTestDesign
//

struct TransitionMatrix<Table: TransitionTable> {
    typealias Subject = Table.Subject
    typealias StateLabel = Table.StateLabel
    typealias EventID = Table.EventID
    typealias Row = (source: StateLabel, event: EventID, destination: StateLabel)

    let states: TransitionStateObservations<StateLabel, Subject>
    let initialStateLabel: StateLabel
    private let events: [EventID]
    private let rules: [TransitionEvent<EventID, StateLabel>]

    init(_ table: Table) {
        states = table.fields.observing(Array(table.states))
        initialStateLabel = table.initialStateLabel
        events = Array(EventID.allCases)
        rules = Array(table.events)
    }

    private func validatedRuleIndices() throws -> [StateLabel: [EventID: Int]] {
        let stateLabels = states.stateLabels
        let stateDomain = try validatedDomain(stateLabels, named: "StateLabel")
        try states.validate(stateDomain)
        guard stateDomain.contains(initialStateLabel) else {
            throw TestDesignError("Initial state '\(initialStateLabel)' is outside the state domain.")
        }
        let eventDomain = try validatedDomain(events, named: "EventID")

        var ruleIndices: [StateLabel: [EventID: Int]] = [:]
        for (index, rule) in rules.enumerated() {
            guard eventDomain.contains(rule.event) else {
                throw TestDesignError("Transition R\(index + 1) refers to an undeclared event '\(rule.event)'.")
            }
            guard stateDomain.contains(rule.destination) else {
                throw TestDesignError("Transition R\(index + 1) refers to an undeclared destination '\(rule.destination)'.")
            }
            let sources: [StateLabel]
            switch rule.source {
            case .any:
                sources = stateLabels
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
        let stateLabels = states.stateLabels
        func rows(from source: StateLabel) -> some Sequence<Row> {
            events.lazy.map { event in
                let destination = ruleIndices[source]?[event].map { rules[$0].destination } ?? source
                return (source: source, event: event, destination: destination)
            }
        }

        // Breadth-first discovery keeps one incoming step on a shortest path to each state.
        var predecessors: [StateLabel: Row] = [:]
        var queue = [initialStateLabel]
        var next = 0
        while next < queue.count {
            let source = queue[next]
            next += 1
            for row in rows(from: source) where row.destination != initialStateLabel && predecessors[row.destination] == nil {
                predecessors[row.destination] = row
                queue.append(row.destination)
            }
        }

        for state in stateLabels where state != initialStateLabel && predecessors[state] == nil {
            throw TestDesignError("State '\(state)' is unreachable from the initial state '\(initialStateLabel)'.")
        }
        return stateLabels.lazy.flatMap { source in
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
