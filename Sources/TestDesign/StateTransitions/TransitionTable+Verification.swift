//
//  TransitionTable+Verification.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

extension TransitionTable {
    /// Runs each cell and reports the outcome to the expansion of `#verifyTransitions`.
    public func _verifyCases<Result>(
        report: (Bool, String) -> Void,
        initial: () throws -> Subject,
        perform: (_ subject: inout Subject, _ event: EventID) throws -> Result,
        expect: (_ result: Result, _ source: StateID, _ event: EventID) throws -> Bool = { _, _, _ in true }
    ) {
        guard let plan = verificationPlan(reportingTo: report) else { return }
        for (cell, preparation) in plan {
            let name = describe(cell)
            do {
                let result = try verify(cell: cell, preparation: preparation, initial: initial) { subject, step in
                    do {
                        return try perform(&subject, step.event)
                    } catch {
                        throw TestDesignError("Sending \(describe(step)): \(error)")
                    }
                }
                let passed = try expect(result, cell.source, cell.event)
                report(passed, passed ? name : "\(name): unexpected result \(String(reflecting: result)).")
            } catch {
                report(false, "\(name): \(error)")
            }
        }
    }

    /// Awaits each cell on the calling actor and reports the outcome to `#verifyTransitions`.
    public nonisolated(nonsending) func _verifyCases<Result>(
        report: (Bool, String) -> Void,
        initial: nonisolated(nonsending) () async throws -> Subject,
        perform: nonisolated(nonsending) (_ subject: inout Subject, _ event: EventID) async throws -> Result,
        expect: nonisolated(nonsending) (_ result: Result, _ source: StateID, _ event: EventID) async throws -> Bool = { _, _, _ in true }
    ) async {
        guard let plan = verificationPlan(reportingTo: report) else { return }
        for (cell, preparation) in plan {
            let name = describe(cell)
            do {
                let result = try await verify(cell: cell, preparation: preparation, initial: initial) { subject, step in
                    do {
                        return try await perform(&subject, step.event)
                    } catch {
                        throw TestDesignError("Sending \(describe(step)): \(error)")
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

private extension TransitionTable {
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
