//
//  RuleTable+Verification.swift
//  SwiftTestDesign
//

/// Verifies a declared table and reports each case to the expansion of `#verifyRules`.
public nonisolated(nonsending) func _verifyRules<Table: RuleTable>(
    _ table: Table, report: (Bool, String) -> Void
) async {
    do {
        let columns = table.columns.ruleColumns
        let rules = table.rows.map { row in
            RuleSpecification(entries: columns.entries(row.fields), disposition: row.disposition)
        }
        let matrix = DecisionMatrix(conditions: columns.domains, rules: rules)
        for row in try matrix.cases(inputsAt: columns.inputsAt) {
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
        "\(describe()), inputs \(String(reflecting: inputs)): expected \(String(reflecting: expected))"
    }
}
