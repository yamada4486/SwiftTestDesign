//
//  RuleColumn.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A finite decision-table condition and the test input for each of its values.
public struct RuleColumn<Value: Hashable & Sendable, Input: Sendable>: Sendable {
    let domain: any RuleColumnDomain
    let inputs: [Input]
    /// Returns the selected value index, or nil for a wildcard.
    let matchIndex: @Sendable (Value, _ ruleName: String) throws -> Int?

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
        self.init(domain: domain, inputs: inputs, matchIndex: domain.index(of:in:))
    }

    private init(domain: any RuleColumnDomain, inputs: [Input], matchIndex: @escaping @Sendable (Value, String) throws -> Int?) {
        self.domain = domain
        self.inputs = inputs
        self.matchIndex = matchIndex
    }

    /// Accepts an exact match or `.any` in this column of a positional rule.
    ///
    /// Supported literals, such as `true` and `42`, express exact matches directly.
    /// Use `.value(nil)` to match only nil in an optional column. The operation still
    /// receives the original representative input for each matching value.
    public func allowingWildcard() -> RuleColumn<RuleMatch<Value>, Input> {
        RuleColumn<RuleMatch<Value>, Input>(domain: domain, inputs: inputs) { [matchIndex] match, ruleName in
            switch match {
            case .any: nil
            case let .value(value): try matchIndex(value, ruleName)
            }
        }
    }
}
