//
//  RuleTable+Verification.swift
//  SwiftTestDesign
//

/// Verifies a declared table and reports each case to the expansion of `#verifyRules`.
public nonisolated(nonsending) func _verifyRules<Table: RuleTable>(
    _ table: Table, report: (Bool, String) -> Void
) async {
    await verifyDecisionCases(report: report, cases: {
        let columns = table.columns.ruleColumns
        let rules = try table.rows.enumerated().map { index, row in
            let entries = try columns.entries(row.fields, index + 1)
            return RuleSpecification(entries: entries, disposition: row.disposition)
        }
        return try DecisionMatrix(conditions: columns.domains, rules: rules).cases(inputsAt: columns.inputsAt)
    }, perform: table.perform, expect: table.expect)
}

/// Verifies supplied inputs against a decision table using equality.
public nonisolated(nonsending) func _verifyRules<Input, Outcome: Equatable>(
    _ table: DecisionTable<Input, Outcome>, report: (Bool, String) -> Void, inputs: [Input],
    perform: nonisolated(nonsending) (Input) async throws -> Outcome
) async {
    await _verifyRules(table, report: report, inputs: inputs, perform: perform, expect: { $0 == $1 })
}

/// Verifies supplied inputs against a decision table using a custom comparison.
public nonisolated(nonsending) func _verifyRules<Input, Actual, Outcome>(
    _ table: DecisionTable<Input, Outcome>, report: (Bool, String) -> Void, inputs: [Input],
    perform: nonisolated(nonsending) (Input) async throws -> Actual,
    expect: nonisolated(nonsending) (Actual, Outcome) async throws -> Bool
) async {
    await verifyDecisionCases(report: report, cases: { try table.rows(for: inputs) }, perform: perform, expect: expect)
}

private nonisolated(nonsending) func verifyDecisionCases<Input, Actual, Outcome>(
    report: (Bool, String) -> Void, cases: () throws -> [DecisionCase<Input, Outcome>],
    perform: nonisolated(nonsending) (Input) async throws -> Actual,
    expect: nonisolated(nonsending) (Actual, Outcome) async throws -> Bool
) async {
    do {
        for row in try cases() {
            let actual: Actual
            do {
                actual = try await perform(row.inputs)
            } catch {
                report(false, "\(row.context), operation threw \(error).")
                continue
            }
            let detail = "\(row.context), actual \(String(reflecting: actual))"
            do {
                let passed = try await expect(actual, row.expected)
                report(passed, "\(detail).")
            } catch {
                report(false, "\(detail), comparison threw \(error).")
            }
        }
    } catch {
        report(false, "Invalid decision table: \(error)")
    }
}

private extension DecisionCase {
    var context: String {
        "\(describe()), inputs \(String(reflecting: inputs)): expected \(String(reflecting: expected))"
    }
}
