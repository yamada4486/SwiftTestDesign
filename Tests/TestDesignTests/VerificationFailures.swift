//
//  VerificationFailures.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import Synchronization
import Testing

final class VerificationIssues: Sendable {
    private let recorded = Mutex<[Issue]>([])

    var issues: [Issue] { recorded.withLock { $0 } }

    func record(_ issue: Issue) -> Bool {
        guard case .expectationFailed = issue.kind else { return false }
        recorded.withLock { $0.append(issue) }
        return true
    }
}

func verificationFailures(
    sourceLocation: SourceLocation = #_sourceLocation, _ body: () -> Void
) -> [String] {
    let captured = VerificationIssues()
    withKnownIssue(sourceLocation: sourceLocation, body, matching: captured.record)
    return captured.issues.flatMap { $0.comments.map(\.rawValue) }
}

func verificationFailures(
    isolation: isolated (any Actor)? = #isolation,
    sourceLocation: SourceLocation = #_sourceLocation, _ body: () async -> Void
) async -> [String] {
    let captured = VerificationIssues()
    await withKnownIssue(isolation: isolation, sourceLocation: sourceLocation, body, matching: captured.record)
    return captured.issues.flatMap { $0.comments.map(\.rawValue) }
}
