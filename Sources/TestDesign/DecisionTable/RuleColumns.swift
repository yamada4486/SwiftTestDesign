//
//  RuleColumns.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// The ordered condition domains, row matching, and representative inputs for a table.
public struct RuleTableColumns<Table: RuleTable>: Sendable {
    let domains: [any RuleColumnDomain]
    let pattern: @Sendable (any RuleRowContent<Table.Fields, Table.Outcome>, _ ruleName: String) throws -> [Int?]
    let inputsAt: @Sendable ([Int]) -> Table.Inputs
}

/// Collects a rule table's typed columns in declaration order.
@resultBuilder
public enum RuleColumnBuilder<Table: RuleTable> {
    /// Preserves the entry and representative input types of every column.
    public static func buildBlock<each Value, each Input>(
        _ columns: repeat RuleColumn<each Value, each Input>
    ) -> RuleTableColumns<Table> where Table.Fields == (repeat each Value), Table.Inputs == (repeat each Input) {
        var domains: [any RuleColumnDomain] = []
        for column in repeat each columns { domains.append(column.domain) }
        return RuleTableColumns(domains: domains, pattern: { content, ruleName in
            // Both builders bind the same value pack to Table.Fields.
            guard let row = content as? RuleRow<Table.Outcome, repeat each Value> else {
                throw TestDesignError("Rule \(ruleName) does not match the declared column types.")
            }
            return try row.pattern(in: repeat (each columns).domain, ruleName: ruleName)
        }, inputsAt: { indices in
            var position = 0
            func input<V, I>(for column: RuleColumn<V, I>) -> I {
                defer { position += 1 }
                return column.inputs[indices[position]]
            }
            return (repeat input(for: each columns))
        })
    }
}
