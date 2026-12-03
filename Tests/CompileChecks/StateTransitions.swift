//
//  StateTransitions.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign

private func checkEmptyScenario() throws {
    try verifyTransitions {} // expected-error {{expected expression of type 'Event' in result builder 'EventBuilder'}}
}

private func checkEmptyAsyncScenario() async throws {
    // expected-error@+1 {{expected expression of type 'AsyncEvent' in result builder 'AsyncEventBuilder'}}
    try await verifyTransitions(isolation: #isolation) {}
}
