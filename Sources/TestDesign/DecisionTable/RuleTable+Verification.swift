//
//  RuleTable+Verification.swift
//  SwiftTestDesign
//

/// Verifies a declared table and reports each case to the expansion of `#verifyRules`.
public nonisolated(nonsending) func _verifyRules<Table: RuleTable>(
    _ table: Table, report: (Bool, String) -> Void
) async {
    do {
        for row in try DecisionMatrix(table).cases() {
            let actual: Table.Actual
            do {
                actual = try await table.perform(row.inputs)
            } catch {
                report(false, "\(row.context), operation threw \(error).")
                continue
            }
            let detail = "\(row.context), actual \(String(reflecting: actual))"
            do {
                let passed = try await table.expect(actual, row.expected)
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
        "\(ruleDescription), inputs \(String(reflecting: inputs)): expected \(String(reflecting: expected))"
    }
}
