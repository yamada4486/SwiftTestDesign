//
//  RuleColumn.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A finite decision-table condition and the test input for each of its values.
public struct RuleColumn<Value: Hashable & Sendable, Input: Sendable>: Sendable {
    let rowColumn: RuleEntryColumn<Value>
    let inputs: [Input]

    /// Uses each value as both a rule entry and a concrete input to the test.
    public init(_ name: String, values: [Value]) where Value == Input {
        self.rowColumn = RuleEntryColumn(ConditionValues(name, values: values))
        self.inputs = values
    }

    /// Maps each rule entry to the concrete input passed to the tested function.
    public init(_ name: String, values: [Value], input: (_ value: Value) -> Input) {
        self.rowColumn = RuleEntryColumn(ConditionValues(name, values: values))
        self.inputs = values.map(input)
    }

    /// Associates the true and false entries with concrete representatives, in that order.
    public init(_ name: String, yes: Input, no: Input) where Value == Bool {
        self.rowColumn = RuleEntryColumn(ConditionValues(name, values: [true, false]))
        self.inputs = [yes, no]
    }

    private init(rowColumn: RuleEntryColumn<Value>, inputs: [Input]) {
        self.rowColumn = rowColumn
        self.inputs = inputs
    }

    /// Accepts an exact match or `.any` in this column of a positional rule.
    ///
    /// Supported literals, such as `true` and `42`, express exact matches directly.
    /// Use `.value(nil)` to match only nil in an optional column. The operation still
    /// receives the original representative input for each matching value.
    public func allowingWildcard() -> RuleColumn<RuleMatch<Value>, Input> {
        RuleColumn<RuleMatch<Value>, Input>(rowColumn: rowColumn.allowingWildcard(), inputs: inputs)
    }
}
