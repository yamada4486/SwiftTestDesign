//
//  DecisionConditionDomain.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// A named value domain. Reference identity associates named rule entries with their declaration.
public protocol DecisionConditionDomain: AnyObject, Sendable {
    /// The name of the condition.
    var name: String { get }
    /// The display labels of the declared values in order.
    var labels: [String] { get }
    /// Checks that the domain contains at least one value and that each value
    /// is unique and compares equal to itself.
    func validate() throws
}

final class ConditionValues<Value: Hashable & Sendable>: DecisionConditionDomain {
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

    func index(of value: Value) -> Int? {
        values.firstIndex(of: value)
    }

    func entry(for value: Value) -> RuleEntry {
        let selection = index(of: value).map(EntryValue.index) ?? .undeclared(String(describing: value))
        return RuleEntry(condition: self, selection: selection)
    }
}

/// Associates the row's entry type with the original condition domain.
struct RuleEntryColumn<Entry: Hashable & Sendable>: Sendable {
    let domain: any DecisionConditionDomain
    private let resolve: @Sendable (Entry) -> RuleEntry

    init(_ values: ConditionValues<Entry>) {
        self.init(domain: values, resolve: values.entry(for:))
    }

    private init(domain: any DecisionConditionDomain, resolve: @escaping @Sendable (Entry) -> RuleEntry) {
        self.domain = domain
        self.resolve = resolve
    }

    var any: RuleEntry { RuleEntry(condition: domain, selection: .any) }

    func entry(for value: Entry) -> RuleEntry { resolve(value) }

    func entry(matching match: RuleMatch<Entry>) -> RuleEntry {
        switch match {
        case .any: any
        case let .value(value): entry(for: value)
        }
    }

    func allowingWildcard() -> RuleEntryColumn<RuleMatch<Entry>> {
        RuleEntryColumn<RuleMatch<Entry>>(domain: domain, resolve: entry(matching:))
    }
}
