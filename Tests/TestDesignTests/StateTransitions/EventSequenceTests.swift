//
//  EventSequenceTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct EventSequenceTests {
    @Test
    func checksTheAccumulatedStateAfterEachEvent() throws {
        var input = ""
        var observations: [String] = []

        try verifyTransitions {
            Event {
                input.append("A")
            } expect: {
                observations.append(input)
            }
            Event {
                input.append("B")
            } expect: {
                observations.append(input)
            }
        }

        #expect(observations == ["A", "AB"])
    }

    @Test
    func propagatesTheVerificationErrorAndSkipsSubsequentEvents() {
        var calls: [String] = []

        #expect(throws: Failure.verification) {
            try verifyTransitions {
                Event {
                    calls.append("first operation")
                } expect: {
                    throw Failure.verification
                }
                Event {
                    calls.append("next operation")
                } expect: {
                    calls.append("next check")
                }
            }
        }

        #expect(calls == ["first operation"])
    }

    @Test
    @MainActor
    func checksEachSyncAndAsyncEventResultBeforeTheNextOperation() async throws {
        var observations: [Int] = []

        try verifyTransitions {
            Event { 1 } expect: { observations.append($0) }
        }

        try await verifyTransitions {
            Event {
                MainActor.preconditionIsolated()
                return observations.count + 1
            } expect: { observations.append($0) }
            AsyncEvent {
                await Task.yield()
                return observations.count + 1
            } expect: { result in
                await Task.yield()
                MainActor.preconditionIsolated()
                observations.append(result)
            }
            Event { observations.count + 1 } expect: { observations.append($0) }
        }

        #expect(observations == [1, 2, 3, 4])
    }

    @Test(arguments: [Failure.operation, .verification])
    @MainActor
    private func propagatesTheFirstAsyncOperationOrVerificationError(_ failure: Failure) async {
        var calls: [String] = []

        await #expect(throws: failure) {
            try await verifyTransitions {
                AsyncEvent {
                    await Task.yield()
                    calls.append("operation")
                    if failure == .operation { throw failure }
                } expect: {
                    await Task.yield()
                    calls.append("check")
                    throw Failure.verification
                }
                Event { calls.append("next operation") } expect: { calls.append("next check") }
            }
        }

        #expect(calls == (failure == .operation ? ["operation"] : ["operation", "check"]))
    }
}

extension EventSequenceTests {
    private enum Failure: Error {
        case operation
        case verification
    }
}
