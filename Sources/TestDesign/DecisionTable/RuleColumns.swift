//
//  RuleColumns.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

/// The ordered columns and representative inputs shared by one or more decision rule sets.
///
/// Pass the columns and their rows to ``RuleTable``.
/// Each rule takes one value per column. The operation receives the corresponding
/// representative inputs in the same order.
public struct RuleColumns<Inputs: Sendable, each Value: Hashable & Sendable>: Sendable {
    private let rowColumns: (repeat RuleEntryColumn<each Value>)
    private let inputsAt: @Sendable ([Int]) -> Inputs

    /// Captures each column's condition values and their representative inputs in declaration order.
    public init<each Input>(_ columns: repeat RuleColumn<each Value, each Input>) where Inputs == (repeat each Input) {
        rowColumns = (repeat (each columns).rowColumn)
        inputsAt = { indices in
            var position = 0
            func input<V, I>(for column: RuleColumn<V, I>) -> I {
                defer { position += 1 }
                return column.inputs[indices[position]]
            }
            return (repeat input(for: each columns))
        }
    }

    /// Collects heterogeneous columns with one declaration per line.
    public init(@RuleColumnBuilder _ columns: () -> Self) {
        self = columns()
    }

    func cases<Outcome>(for rows: [RuleRow<Outcome, repeat each Value>]) throws -> [DecisionCase<Inputs, Outcome>] {
        let matrix = DecisionMatrix(repeat each rowColumns, rules: rows)
        return try matrix.cases(inputsAt: inputsAt)
    }
}

/// Collects fixed-width, heterogeneous columns in their declaration order.
@resultBuilder
public enum RuleColumnBuilder {
    /// Preserves the individual rule value and input types of every column.
    public static func buildBlock<each Value, each Input>(
        _ columns: repeat RuleColumn<each Value, each Input>
    ) -> RuleColumns<(repeat each Input), repeat each Value> {
        RuleColumns(repeat each columns)
    }
}
