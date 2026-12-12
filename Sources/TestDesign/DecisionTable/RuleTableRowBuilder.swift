//
//  RuleTableRowBuilder.swift
//  SwiftTestDesign
//

/// A collected row with the entry and outcome types of its enclosing table.
public struct RuleTableRow<Table: RuleTableOperation>: Sendable {
    let content: any RuleRowContent<Table.Fields, Table.Outcome>
    var disposition: RuleDisposition<Table.Outcome> { content.disposition }
}

/// Collects a rule table's rows in declaration order, including rows supplied in collections and loops.
@resultBuilder
public enum RuleTableRowBuilder<Table: RuleTableOperation> {
    /// Checks each entry and the outcome against the table's declared types.
    public static func buildExpression<each Value>(
        _ row: RuleRow<Table.Outcome, repeat each Value>
    ) -> [RuleTableRow<Table>] where Table.Fields == (repeat each Value) {
        [RuleTableRow(content: row)]
    }

    /// Includes previously declared rules in collection order.
    public static func buildExpression<each Value>(
        _ rows: some Collection<RuleRow<Table.Outcome, repeat each Value>>
    ) -> [RuleTableRow<Table>] where Table.Fields == (repeat each Value) {
        rows.map { RuleTableRow(content: $0) }
    }

    /// Includes rows collected by another row declaration for the same table.
    public static func buildExpression(_ rows: any Collection<RuleTableRow<Table>>) -> [RuleTableRow<Table>] {
        Array(rows)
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
