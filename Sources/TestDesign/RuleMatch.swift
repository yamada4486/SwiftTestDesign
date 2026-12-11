//
//  RuleMatch.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// An exact value or a wildcard in a decision rule, state observation, or transition source.
///
/// Enable wildcard entries in a ``RuleColumn`` with `allowingWildcard()`.
/// Use `fieldsMatching:` in a ``TransitionState`` to leave selected fields unconstrained,
/// or `from: .any` in a ``TransitionEvent`` to match every source state.
public enum RuleMatch<Value: Equatable>: Equatable {
    /// Matches the given value, including `.value(nil)` for an optional field.
    case value(Value)
    /// Matches every value, including `nil` for an optional field.
    case any

    func overlaps(_ other: Self) -> Bool {
        switch (self, other) {
        case let (.value(left), .value(right)): left == right
        default: true
        }
    }
}

extension RuleMatch: Hashable where Value: Hashable {}
extension RuleMatch: Sendable where Value: Sendable {}

extension RuleMatch: ExpressibleByBooleanLiteral where Value == Bool {
    public init(booleanLiteral value: Bool) { self = .value(value) }
}

extension RuleMatch: ExpressibleByIntegerLiteral where Value: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Value.IntegerLiteralType) {
        self = .value(Value(integerLiteral: value))
    }
}

extension RuleMatch: ExpressibleByFloatLiteral where Value: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Value.FloatLiteralType) {
        self = .value(Value(floatLiteral: value))
    }
}

extension RuleMatch: ExpressibleByUnicodeScalarLiteral where Value: ExpressibleByUnicodeScalarLiteral {
    public init(unicodeScalarLiteral value: Value.UnicodeScalarLiteralType) {
        self = .value(Value(unicodeScalarLiteral: value))
    }
}

extension RuleMatch: ExpressibleByExtendedGraphemeClusterLiteral where Value: ExpressibleByExtendedGraphemeClusterLiteral {
    public init(extendedGraphemeClusterLiteral value: Value.ExtendedGraphemeClusterLiteralType) {
        self = .value(Value(extendedGraphemeClusterLiteral: value))
    }
}

extension RuleMatch: ExpressibleByStringLiteral where Value: ExpressibleByStringLiteral {
    public init(stringLiteral value: Value.StringLiteralType) {
        self = .value(Value(stringLiteral: value))
    }
}

extension RuleMatch: ExpressibleByStringInterpolation where Value: ExpressibleByStringInterpolation {
    public init(stringInterpolation: Value.StringInterpolation) {
        self = .value(Value(stringInterpolation: stringInterpolation))
    }
}
