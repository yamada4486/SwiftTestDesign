//
//  Event.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// An operation and the observations to check immediately after it.
public struct Event {
    let run: () throws -> Void

    /// Pairs an operation with the assertions that should follow it.
    public init(perform: @escaping () throws -> Void, expect: @escaping () throws -> Void) {
        run = {
            try perform()
            try expect()
        }
    }

    /// Passes the operation's return value to its assertions.
    public init<Result>(perform: @escaping () throws -> Result, expect: @escaping (_ result: Result) throws -> Void) {
        run = { try expect(perform()) }
    }
}

/// Collects events in the order they appear in a scenario.
@resultBuilder
public enum EventBuilder {
    /// Collects one or more events in declaration order.
    public static func buildBlock(_ first: Event, _ remaining: Event...) -> [Event] {
        [first] + remaining
    }
}

/// Verifies state transitions in declaration order by checking the state after each event.
///
/// If an operation or assertion throws, the sequence stops and propagates the error.
public func verifyTransitions(@EventBuilder _ events: () -> [Event]) throws {
    for event in events() {
        try event.run()
    }
}
