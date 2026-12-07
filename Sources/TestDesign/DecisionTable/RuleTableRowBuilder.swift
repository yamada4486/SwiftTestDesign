//
//  RuleTableRowBuilder.swift
//  SwiftTestDesign
//

/// A collected row with the entry and outcome types of its enclosing table.
public struct RuleTableRow<Table: RuleTableOperation>: Sendable {
    let fields: Table.Fields?
    let disposition: RuleDisposition<Table.Outcome>
}

/// Collects a rule table's rows in declaration order, including rows supplied in arrays and loops.
@resultBuilder
public enum RuleTableRowBuilder<Table: RuleTableOperation> {
    /// Checks each entry and the outcome against the table's declared types.
    public static func buildExpression<each Value>(
        _ row: RuleRow<Table.Outcome, repeat each Value>
    ) -> [RuleTableRow<Table>] where Table.Fields == (repeat each Value) {
        [RuleTableRow(fields: row.values, disposition: row.disposition)]
    }

    /// Includes an array of previously declared positional rows.
    public static func buildExpression<each Value>(
        _ rows: [RuleRow<Table.Outcome, repeat each Value>]
    ) -> [RuleTableRow<Table>] where Table.Fields == (repeat each Value) {
        rows.map { RuleTableRow(fields: $0.values, disposition: $0.disposition) }
    }

    /// Includes a row for a dynamic array of columns.
    public static func buildExpression<Value>(
        _ row: RuleArrayRow<Value, Table.Outcome>
    ) -> [RuleTableRow<Table>] where Table.Fields == [RuleMatch<Value>] {
        [RuleTableRow(fields: row.disposition.isFallback ? nil : row.matches, disposition: row.disposition)]
    }

    /// Includes rows for a dynamic array of columns.
    public static func buildExpression<Value>(
        _ rows: [RuleArrayRow<Value, Table.Outcome>]
    ) -> [RuleTableRow<Table>] where Table.Fields == [RuleMatch<Value>] {
        rows.map { RuleTableRow(fields: $0.disposition.isFallback ? nil : $0.matches, disposition: $0.disposition) }
    }

    /// Collects the rows from successive declarations.
    public static func buildBlock(_ components: [RuleTableRow<Table>]...) -> [RuleTableRow<Table>] {
        components.flatMap { $0 }
    }

    /// Includes all iterations of a loop in order.
    public static func buildArray(_ iterations: [[RuleTableRow<Table>]]) -> [RuleTableRow<Table>] {
        iterations.flatMap { $0 }
    }
}
