/// A ``TransitionTableDefinition`` bound to the subject factory and event handler under test.
///
/// Pass this value to `#verifyTransitions` to record one expectation for each
/// state and event pair, including pairs omitted from the transition rules.
public struct TransitionTable {
    private let run: ((Bool, String) -> Void) -> Void

    /// Creates a verification that evaluates `initial` once for each cell.
    /// Return a fresh instance from the factory when the subject is a reference type.
    /// After the cell reaches its expected destination, `expect` receives the result
    /// of its event, the source state, and the event. Preparation steps skip this check.
    /// Returning `false` or throwing from `expect` fails that cell and verification continues.
    public init<Subject, StateID, EventID, Result>(
        _ table: TransitionTableDefinition<Subject, StateID, EventID>,
        initial: @escaping () throws -> Subject,
        perform: @escaping (_ subject: inout Subject, _ event: EventID) throws -> Result,
        expect: @escaping (_ result: Result, _ source: StateID, _ event: EventID) throws -> Bool = { _, _, _ in true }
    ) {
        run = { report in
            guard let plan = table.verificationPlan(reportingTo: report) else { return }
            for (cell, preparation) in plan {
                let name = table.describe(cell)
                do {
                    let result = try table.verify(cell: cell, preparation: preparation, initial: initial) { subject, step in
                        do {
                            return try perform(&subject, step.event)
                        } catch {
                            throw TestDesignError("Sending \(table.describe(step)): \(error)")
                        }
                    }
                    let passed = try expect(result, cell.source, cell.event)
                    report(passed, passed ? name : "\(name): unexpected result \(String(reflecting: result)).")
                } catch {
                    report(false, "\(name): \(error)")
                }
            }
        }
    }

    /// Reports verification outcomes to the expansion of `#verifyTransitions`.
    public func _verifyCases(_ report: (_ passed: Bool, _ detail: String) -> Void) {
        run(report)
    }
}

/// A ``TransitionTableDefinition`` bound to an asynchronous subject factory and event handler.
///
/// Use `await #verifyTransitions(table)` to check every cell on the calling actor.
public struct AsyncTransitionTable {
    private let run: nonisolated(nonsending) ((Bool, String) -> Void) async -> Void

    /// Creates a verification that awaits a fresh initial subject, then sends
    /// preparation events and the cell's own event in order. After the destination
    /// matches, the verifier awaits `expect` with the cell's result, source, and event.
    /// A `false` result from `expect` or an error in any step fails that cell and verification continues.
    public init<Subject, StateID, EventID, Result>(
        _ table: TransitionTableDefinition<Subject, StateID, EventID>,
        initial: nonisolated(nonsending) @escaping () async throws -> Subject,
        perform: nonisolated(nonsending) @escaping (_ subject: inout Subject, _ event: EventID) async throws -> Result,
        expect: nonisolated(nonsending) @escaping (_ result: Result, _ source: StateID, _ event: EventID) async throws -> Bool = { _, _, _ in true }
    ) {
        run = { report in
            guard let plan = table.verificationPlan(reportingTo: report) else { return }
            for (cell, preparation) in plan {
                let name = table.describe(cell)
                do {
                    let result = try await table.verify(cell: cell, preparation: preparation, initial: initial) { subject, step in
                        do {
                            return try await perform(&subject, step.event)
                        } catch {
                            throw TestDesignError("Sending \(table.describe(step)): \(error)")
                        }
                    }
                    let passed = try await expect(result, cell.source, cell.event)
                    report(passed, passed ? name : "\(name): unexpected result \(String(reflecting: result)).")
                } catch {
                    report(false, "\(name): \(error)")
                }
            }
        }
    }

    /// Reports asynchronous verification outcomes to the expansion of `#verifyTransitions`.
    public nonisolated(nonsending) func _verifyCases(_ report: (_ passed: Bool, _ detail: String) -> Void) async {
        await run(report)
    }
}

private extension TransitionTableDefinition {
    func verificationPlan(
        reportingTo report: (Bool, String) -> Void
    ) -> (some Sequence<(cell: Row, preparation: [Row])>)? {
        let plan = Result { try verificationPlan() }
        if case let .failure(error) = plan {
            report(false, "Invalid transition table: \(error)")
        }
        return try? plan.get()
    }

    func verify<Result>(
        cell: Row, preparation: [Row],
        initial: () throws -> Subject,
        perform: (inout Subject, Row) throws -> Result
    ) throws -> Result {
        var subject = try initial()
        try checkInitial(subject, for: cell)
        for step in preparation {
            _ = try perform(&subject, step)
            try checkPreparation(subject, after: step, for: cell)
        }
        let result = try perform(&subject, cell)
        try checkDestination(subject, for: cell)
        return result
    }

    nonisolated(nonsending) func verify<Result>(
        cell: Row, preparation: [Row],
        initial: nonisolated(nonsending) () async throws -> Subject,
        perform: nonisolated(nonsending) (inout Subject, Row) async throws -> Result
    ) async throws -> Result {
        var subject = try await initial()
        try checkInitial(subject, for: cell)
        for step in preparation {
            _ = try await perform(&subject, step)
            try checkPreparation(subject, after: step, for: cell)
        }
        let result = try await perform(&subject, cell)
        try checkDestination(subject, for: cell)
        return result
    }

    func checkInitial(_ subject: Subject, for cell: Row) throws {
        try states.check(subject, matches: initialState, context: "Initial subject for state '\(cell.source)' and event '\(cell.event)'")
    }

    func checkPreparation(_ subject: Subject, after step: Row, for cell: Row) throws {
        try states.check(subject, matches: step.destination, context: "Preparing '\(cell.source)' via \(step.source) × \(step.event)")
    }

    func checkDestination(_ subject: Subject, for cell: Row) throws {
        try states.check(subject, matches: cell.destination, context: "After \(cell.source) × \(cell.event) → \(cell.destination)")
    }

    func describe(_ cell: Row) -> String {
        "\(cell.source) × \(cell.event) → \(cell.destination)"
    }
}
