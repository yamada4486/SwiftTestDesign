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
    let domains: [any DecisionConditionDomain]
    let entries: @Sendable (Table.Fields?, Int) throws -> [RuleEntry]
    let inputsAt: @Sendable ([Int]) -> Table.Inputs

    /// Returns the ordered columns collected by the builder.
    public var ruleColumns: Self { self }
}

/// Collects typed columns or a homogeneous array of columns for a rule table.
@resultBuilder
public enum RuleColumnBuilder<Table: RuleTableOperation> {
    /// Preserves the entry and representative input types of every column.
    public static func buildBlock<each Value, each Input>(
        _ columns: repeat RuleColumn<each Value, each Input>
    ) -> RuleTableColumns<Table> where Table.Fields == (repeat each Value), Table.Inputs == (repeat each Input) {
        var domains: [any DecisionConditionDomain] = []
        for column in repeat each columns { domains.append(column.rowColumn.domain) }
        return RuleTableColumns(domains: domains, entries: { fields, _ in
            ruleEntries(for: fields, columns: repeat (each columns).rowColumn)
        }, inputsAt: { indices in
            var position = 0
            func input<V, I>(for column: RuleColumn<V, I>) -> I {
                defer { position += 1 }
                return column.inputs[indices[position]]
            }
            return (repeat input(for: each columns))
        })
    }

    /// Collects a dynamic array. Rows use an array of matches and inputs follow column order.
    public static func buildBlock<Value, Input>(
        _ columns: [RuleColumn<Value, Input>]
    ) -> RuleTableColumns<Table> where Table.Fields == [RuleMatch<Value>], Table.Inputs == [Input] {
        let rowColumns = columns.map(\.rowColumn)
        return RuleTableColumns(domains: rowColumns.map(\.domain), entries: { fields, number in
            guard let fields else { return rowColumns.map(\.any) }
            guard fields.count == columns.count else {
                throw TestDesignError("Rule R\(number) requires one entry per column (expected \(columns.count), found \(fields.count)).")
            }
            return zip(rowColumns, fields).map { $0.entry(matching: $1) }
        }, inputsAt: { indices in
            zip(columns, indices).map { $0.inputs[$1] }
        })
    }
}
