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
    var domain: any ConditionDomain { get }

    /// Returns the index of the input's value in the domain, or throws if the value is undeclared.
    func valueIndex(for input: Input) throws -> Int
}

/// A named condition that classifies a test input into one of its declared values.
public struct DecisionCondition<Input: Sendable, Value: Hashable & Sendable>: DecisionTableCondition {
    let values: ConditionValues<Value>
    private let valueOf: @Sendable (Input) -> Value

    public var domain: any ConditionDomain { values }

    /// Creates a condition with a finite set of possible values.
    public init(_ name: String, values: [Value], evaluating valueOf: @escaping @Sendable (Input) -> Value) {
        self.values = ConditionValues(name, values: values)
        self.valueOf = valueOf
    }

    public func valueIndex(for input: Input) throws -> Int {
        let value = valueOf(input)
        guard let index = values.index(of: value) else {
            throw TestDesignError("Condition '\(values.name)' produced the undeclared value \(value) for input \(input).")
        }
        return index
    }

    /// Returns the rule entry that requires this condition to have the specified value.
    public func `is`(_ value: Value) -> DecisionEntry<Input> {
        DecisionEntry(entry: values.entry(matching: .value(value)))
    }

    /// A wildcard entry that accepts every declared value of this condition.
    public var any: DecisionEntry<Input> {
        DecisionEntry(entry: values.entry(matching: .any))
    }
}

public extension DecisionCondition where Value == Bool {
    /// Creates a condition whose possible values are true and false.
    init(_ name: String, isSatisfiedBy predicate: @escaping @Sendable (Input) -> Bool) {
        self.init(name, values: [true, false], evaluating: predicate)
    }
}

/// A named decision-table column that classifies a concrete input.
public typealias Condition<Input: Sendable, Value: Hashable & Sendable> = DecisionCondition<Input, Value>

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
