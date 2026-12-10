//
//  TransitionTable+Verification.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// Runs each cell on the calling actor and reports the outcome to the expansion of `#verifyTransitions`.
public nonisolated(nonsending) func _verifyTransitions<Table: TransitionTable>(
    _ table: Table, report: (Bool, String) -> Void
) async {
    let matrix = TransitionMatrix(table)
    do {
        for (cell, preparation) in try matrix.verificationPlan() {
            let name = matrix.describe(cell)
            let result: Table.Actual
            do {
                result = try await matrix.verify(cell: cell, preparation: preparation, table: table)
            } catch {
                report(false, "\(name): \(error)")
                continue
            }
            do {
                let passed = try await table.expect(result, cell.source, cell.event)
                report(passed, passed ? name : "\(name): unexpected result \(String(reflecting: result)).")
            } catch {
                report(false, "\(name): actual \(String(reflecting: result)), comparison threw \(error).")
            }
        }
    } catch {
        report(false, "Invalid transition table: \(error)")
    }
}

private extension TransitionMatrix {
    nonisolated(nonsending) func verify(
        cell: Row, preparation: [Row], table: Table
    ) async throws -> Table.Actual {
        var subject: Subject
        do {
            subject = try await table.initialSubject
        } catch {
            throw TestDesignError("Creating initial subject: \(error)")
        }
        nonisolated(nonsending) func send(_ step: Row) async throws -> Table.Actual {
            do {
                return try await table.perform(&subject, step.event)
            } catch {
                throw TestDesignError("Sending \(describe(step)): \(error)")
            }
        }

        try checkInitial(subject, for: cell)
        for step in preparation {
            _ = try await send(step)
            try checkPreparation(subject, after: step, for: cell)
        }
        let result = try await send(cell)
        try checkDestination(subject, for: cell)
        return result
    }

    func checkInitial(_ subject: Subject, for cell: Row) throws {
        try states.check(subject, matches: initialStateLabel, context: "Initial subject for state '\(cell.source)' and event '\(cell.event)'")
    }

    func checkPreparation(_ subject: Subject, after step: Row, for cell: Row) throws {
        try states.check(subject, matches: step.destination, context: "Preparing '\(cell.source)' via \(step.source) × \(step.event)")
    }

    func checkDestination(_ subject: Subject, for cell: Row) throws {
        try states.check(subject, matches: cell.destination, context: "After \(describe(cell))")
    }

    func describe(_ cell: Row) -> String {
        "\(cell.source) × \(cell.event) → \(cell.destination)"
    }
}
