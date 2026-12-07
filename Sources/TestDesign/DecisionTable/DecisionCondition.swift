//
//  DecisionCondition.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A condition declaration that can share a decision table with conditions of different value types.
public protocol DecisionTableCondition<Input>: Sendable {
    /// The concrete input classified by the condition.
    associatedtype Input: Sendable

    /// The value domain shared by this condition and its rule entries.
    var domain: any DecisionConditionDomain { get }

    /// Returns the index of the input's value in the domain, or throws if the value is undeclared.
    func valueIndex(for input: Input) throws -> Int
}

/// A named condition that classifies a test input into one of its declared values.
public struct DecisionCondition<Input: Sendable, Value: Hashable & Sendable>: DecisionTableCondition {
    let rowColumn: RuleEntryColumn<Value>
    private let classify: @Sendable (Input) throws -> Int

    public var domain: any DecisionConditionDomain { rowColumn.domain }

    /// Creates a condition with a finite set of possible values.
    public init(_ name: String, values: [Value], evaluating valueOf: @escaping @Sendable (Input) -> Value) {
        let domain = ConditionValues(name, values: values)
        self.init(rowColumn: RuleEntryColumn(domain)) { input in
            let value = valueOf(input)
            guard let index = domain.index(of: value) else {
                throw TestDesignError("Condition '\(name)' produced the undeclared value \(value) for input \(input).")
            }
            return index
        }
    }

    private init(rowColumn: RuleEntryColumn<Value>, classify: @escaping @Sendable (Input) throws -> Int) {
        self.rowColumn = rowColumn
        self.classify = classify
    }

    /// Accepts `.any` or `.value(...)` in this column of a positional rule.
    /// The condition still classifies inputs using its original value domain.
    public func allowingWildcard() -> DecisionCondition<Input, RuleMatch<Value>> {
        DecisionCondition<Input, RuleMatch<Value>>(rowColumn: rowColumn.allowingWildcard(), classify: classify)
    }

    public func valueIndex(for input: Input) throws -> Int {
        try classify(input)
    }

    /// Creates a named rule entry for this condition using its declared row value type.
    public func `is`(_ value: Value) -> DecisionEntry<Input> {
        DecisionEntry(entry: rowColumn.entry(for: value))
    }

    /// A wildcard entry that accepts every declared value of this condition.
    public var any: DecisionEntry<Input> {
        DecisionEntry(entry: rowColumn.any)
    }
}

public extension DecisionCondition where Value == Bool {
    /// Creates a condition whose possible values are true and false.
    init(_ name: String, isSatisfiedBy predicate: @escaping @Sendable (Input) -> Bool) {
        self.init(name, values: [true, false], evaluating: predicate)
    }
}

extension DecisionCondition where Value: CaseIterable {
    /// Uses the values of a finite enumeration in their declared iteration order.
    public init(_ name: String, _ valueOf: @escaping @Sendable (Input) -> Value) {
        self.init(name, values: Array(Value.allCases), evaluating: valueOf)
    }
}

extension DecisionCondition where Value == Bool {
    /// Declares a Boolean column in the order true, false.
    public init(_ name: String, _ keyPath: KeyPath<Input, Bool> & Sendable) {
        self.init(name, isSatisfiedBy: { $0[keyPath: keyPath] })
    }
}
