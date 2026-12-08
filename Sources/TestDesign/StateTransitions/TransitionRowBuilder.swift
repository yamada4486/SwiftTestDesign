//
//  TransitionRowBuilder.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// Collects the ``TransitionState`` or ``TransitionEvent`` declarations in a state transition table.
@resultBuilder
public enum TransitionRowBuilder<Row> {
    /// Gives each row the state, field, or event types declared by its table.
    public static func buildExpression(_ row: Row) -> [Row] { [row] }

    /// Includes previously declared rows in collection order.
    public static func buildExpression(_ rows: some Collection<Row>) -> [Row] {
        Array(rows)
    }

    /// Collects rows in declaration order.
    public static func buildBlock(_ components: [Row]...) -> [Row] {
        components.flatMap { $0 }
    }

    /// Includes the rows from each iteration of a `for` loop in iteration order.
    public static func buildArray(_ iterations: [[Row]]) -> [Row] {
        iterations.flatMap { $0 }
    }
}
