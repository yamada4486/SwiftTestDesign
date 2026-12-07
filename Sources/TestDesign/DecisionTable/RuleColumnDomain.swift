//
//  RuleColumnDomain.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// The information needed to validate and describe a column of any value type.
protocol RuleColumnDomain: Sendable {
    var name: String { get }
    var labels: [String] { get }
    func validate() throws
}

struct ConditionValues<Value: Hashable & Sendable>: RuleColumnDomain {
    let name: String
    let labels: [String]
    private let values: [Value]

    init(_ name: String, values: [Value]) {
        self.name = name
        self.values = values
        labels = values.map { String(describing: $0) }
    }

    func validate() throws {
        guard !values.isEmpty else { throw TestDesignError("Condition '\(name)' must declare at least one value.") }
        var seen = Set<Value>()
        for value in values {
            guard value == value else { throw TestDesignError("Value \(value) in condition '\(name)' does not compare equal to itself.") }
            guard seen.insert(value).inserted else { throw TestDesignError("Condition '\(name)' declares the value \(value) more than once.") }
        }
    }

    func index(of value: Value, in ruleName: String) throws -> Int {
        guard let index = values.firstIndex(of: value) else {
            throw TestDesignError("Rule \(ruleName) uses the undeclared value \(value) for condition '\(name)'.")
        }
        return index
    }
}
