//
//  AsyncEvent.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

/// An operation and its observations, either of which may suspend.
public struct AsyncEvent {
    private let operation: Operation

    /// Awaits the operation and passes its result to the assertions that follow it.
    public init<Result: Sendable>(
        perform: @escaping @isolated(any) () async throws -> Result,
        expect: @escaping @isolated(any) (_ result: Result) async throws -> Void
    ) {
        operation = .asynchronous { try await expect(perform()) }
    }

    init(_ event: Event) {
        operation = .synchronous(event)
    }

    func run(isolation: isolated (any Actor)?) async throws {
        switch operation {
        case .synchronous(let event):
            try event.run()
        case .asynchronous(let run):
            try await run()
        }
    }
}

extension AsyncEvent {
    private enum Operation {
        case synchronous(Event)
        case asynchronous(@isolated(any) () async throws -> Void)
    }
}

/// Collects synchronous and asynchronous events in declaration order.
@resultBuilder
public enum AsyncEventBuilder {
    /// Includes an event that may suspend.
    public static func buildExpression(_ event: AsyncEvent) -> AsyncEvent { event }

    /// Includes a synchronous event in an asynchronous scenario.
    public static func buildExpression(_ event: Event) -> AsyncEvent { AsyncEvent(event) }

    /// Collects one or more events in declaration order.
    public static func buildBlock(_ first: AsyncEvent, _ remaining: AsyncEvent...) -> [AsyncEvent] {
        [first] + remaining
    }
}

/// Awaits each operation and its observations before starting the next event.
///
/// If an operation or assertion throws, the sequence stops and propagates the error.
public func verifyTransitions(
    isolation: isolated (any Actor)? = #isolation,
    @AsyncEventBuilder _ events: () async -> [AsyncEvent]
) async throws {
    for event in await events() {
        try await event.run(isolation: isolation)
    }
}
