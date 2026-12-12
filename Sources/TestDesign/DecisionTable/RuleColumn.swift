//
//  RuleColumn.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A finite decision-table condition and the test input for each of its values.
public struct RuleColumn<Value: Hashable & Sendable, Input: Sendable>: Sendable {
    let domain: ConditionValues<Value>
    let inputs: [Input]

    /// Uses each value as both a rule entry and a concrete input to the test.
    public init(_ name: String, values: [Value]) where Value == Input {
        self.init(domain: ConditionValues(name, values: values), inputs: values)
    }

    /// Maps each rule entry to the concrete input passed to the tested function.
    public init(_ name: String, values: [Value], input: (_ value: Value) -> Input) {
        self.init(domain: ConditionValues(name, values: values), inputs: values.map(input))
    }

    /// Associates the true and false entries with concrete representatives, in that order.
    public init(_ name: String, yes: Input, no: Input) where Value == Bool {
        self.init(domain: ConditionValues(name, values: [true, false]), inputs: [yes, no])
    }

    private init(domain: ConditionValues<Value>, inputs: [Input]) {
        self.domain = domain
        self.inputs = inputs
    }
}
