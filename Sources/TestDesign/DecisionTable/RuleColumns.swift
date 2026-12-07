//
//  RuleColumns.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// The columns produced by a rule table's column builder.
public protocol RuleColumnContent<Table> {
    /// The table that supplies the input and row entry types.
    associatedtype Table: RuleTableOperation

    /// The declared columns in table order.
    var ruleColumns: RuleTableColumns<Table> { get }
}

/// The ordered condition domains, row matching, and representative inputs for a table.
public struct RuleTableColumns<Table: RuleTableOperation>: RuleColumnContent, Sendable {
    let domains: [any RuleColumnDomain]
    let pattern: @Sendable (Table.Fields?, _ ruleName: String) throws -> [Int?]
    let inputsAt: @Sendable ([Int]) -> Table.Inputs

    /// Returns the ordered columns collected by the builder.
    public var ruleColumns: Self { self }
}

/// Collects a rule table's typed columns in declaration order.
@resultBuilder
public enum RuleColumnBuilder<Table: RuleTableOperation> {
    /// Preserves the entry and representative input types of every column.
    public static func buildBlock<each Value, each Input>(
        _ columns: repeat RuleColumn<each Value, each Input>
    ) -> RuleTableColumns<Table> where Table.Fields == (repeat each Value), Table.Inputs == (repeat each Input) {
        var domains: [any RuleColumnDomain] = []
        for column in repeat each columns { domains.append(column.domain) }
        return RuleTableColumns(domains: domains, pattern: { [count = domains.count] fields, ruleName in
            guard let fields else { return Array(repeating: nil, count: count) }
            var indices: [Int?] = []
            for (column, value) in repeat (each columns, each fields) {
                indices.append(try column.matchIndex(value, ruleName))
            }
            return indices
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
