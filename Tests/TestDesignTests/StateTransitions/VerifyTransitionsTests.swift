//
//  VerifyTransitionsTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import TestDesign
import Testing

struct VerifyTransitionsTests {
    private enum Mode: CaseIterable { case viewing, editing }
    private enum Input: CaseIterable { case edit, shrink }

    private struct Sheet {
        var isEditing: Bool
        var requests = 0
    }

    private struct SheetTable<Actual>: TransitionTable {
        typealias EventID = Input

        var initialStateID = Mode.viewing
        let fields = StateFields(\.isEditing, \.requests)
        var additionalEvents: [TransitionEvent<Input, Mode>] = []

        var makeSheet: nonisolated(nonsending) () async throws -> Sheet = { Sheet(isEditing: false) }
        let send: nonisolated(nonsending) (inout Sheet, Input) async throws -> Actual
        var check: nonisolated(nonsending) (Actual, Mode, Input) async throws -> Bool = { _, _, _ in true }

        nonisolated(nonsending) var initialSubject: Sheet {
            get async throws {
                try await makeSheet()
            }
        }

        nonisolated(nonsending) func perform(_ sheet: inout Sheet, _ event: Input) async throws -> Actual {
            try await send(&sheet, event)
        }

        nonisolated(nonsending) func expect(_ actual: Actual, _ source: Mode, _ event: Input) async throws -> Bool {
            try await check(actual, source, event)
        }

        var states: some StateRows {
            TransitionState(id: .viewing, fieldsMatching: .value(false), .any)
            TransitionState(id: .editing, fieldsMatching: .value(true), .any)
        }

        var events: some EventColumns {
            TransitionEvent(id: .edit, from: .viewing, to: .editing)
            additionalEvents
        }
    }

    @Test
    func runsExplicitAndImplicitTransitionsOnIndependentSubjects() async {
        var cells: [String] = []
        let table = SheetTable(send: { sheet, event in
            sheet.requests += 1
            if event == .edit { sheet.isEditing = true }
            return sheet.requests
        }, check: { requests, source, event in
            cells.append("\(source) \(event)")
            return requests == (source == .viewing ? 1 : 2)
        })
        await #verifyTransitions(table)
        #expect(cells == ["viewing edit", "viewing shrink", "editing edit", "editing shrink"])
    }

    @Test
    func aFailedResultComparisonReportsTheCellAndContinues() async {
        var checked: [Input] = []
        let table = SheetTable(send: { sheet, event in
            if event == .edit { sheet.isEditing = true }
            return sheet.isEditing
        }, check: { result, _, event in
            checked.append(event)
            return result
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures == ["viewing × shrink → viewing: unexpected result false."])
        #expect(checked == [.edit, .shrink, .edit, .shrink])
    }

    @Test
    func invalidRulesFailBeforePreparingAnySubject() async {
        var prepared = 0
        var performed = 0
        let table = SheetTable(additionalEvents: [
            TransitionEvent(id: .shrink, from: .editing, to: .viewing),
            TransitionEvent(id: .shrink, from: .editing, to: .editing),
        ], makeSheet: {
            prepared += 1
            return Sheet(isEditing: false)
        }, send: { _, _ in performed += 1 })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures == ["Invalid transition table: Transitions R2 and R3 both match state 'editing' and event 'shrink'."])
        #expect(prepared == 0)
        #expect(performed == 0)
    }

    @Test
    func anUnreachableStateStopsVerificationBeforeCreatingAnySubject() async {
        var created = 0
        var sent: [Input] = []
        let table = SheetTable(initialStateID: .editing, makeSheet: {
            created += 1
            return Sheet(isEditing: true)
        }, send: { _, event in sent.append(event) })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures == ["Invalid transition table: State 'viewing' is unreachable from the initial state 'editing'."])
        #expect(created == 0)
        #expect(sent.isEmpty)
    }

    @Test
    func checksTheInitialStateAgainBeforeEachCell() async {
        var created = 0
        var sent: [Input] = []
        let table = SheetTable(makeSheet: {
            created += 1
            return Sheet(isEditing: created > 1)
        }, send: { sheet, event in
            sent.append(event)
            if event == .edit { sheet.isEditing = true }
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures.count == 3)
        #expect(failures.allSatisfy { $0.contains("expected state 'viewing'. \(\Sheet.isEditing): expected false, observed true.") })
        #expect(created == 4)
        #expect(sent == [.edit])
    }

    @Test
    func aThrowingInitialSubjectIdentifiesTheCellAndSkipsItsEvent() async {
        enum Failure: Error { case unavailable }
        var created = 0
        var checked: [Input] = []
        let table = SheetTable(makeSheet: {
            created += 1
            if created == 1 { throw Failure.unavailable }
            return Sheet(isEditing: false)
        }, send: { sheet, event in
            if event == .edit { sheet.isEditing = true }
        }, check: { _, _, event in
            checked.append(event)
            return true
        })

        let failures = await verificationFailures { await #verifyTransitions(table) }
        #expect(failures == ["viewing × edit → editing: Creating initial subject: unavailable"])
        #expect(checked == [.shrink, .edit, .shrink])
    }

    private enum Stage: CaseIterable { case finished, queued, running }
    private enum JobEvent: CaseIterable { case advance }
    private final class Job {
        var stage = Stage.queued
        var visited: [Stage] = []
    }

    private struct JobTable: TransitionTable {
        typealias EventID = JobEvent

        let initialStateID = Stage.queued
        let fields = StateFields(\.stage)

        var makeJob: () -> Job = { Job() }
        let advance: nonisolated(nonsending) (Job) async throws -> Void
        let check: (Stage) -> Void

        var initialSubject: Job { makeJob() }

        nonisolated(nonsending) func perform(_ job: inout Job, _ event: JobEvent) async throws {
            try await advance(job)
        }

        func expect(_ actual: Void, _ source: Stage, _ event: JobEvent) -> Bool {
            check(source)
            return true
        }

        var states: some StateRows {
            for stage in Stage.allCases { TransitionState(id: stage, fields: stage) }
        }

        var events: some EventColumns {
            TransitionEvent(id: .advance, from: .queued, to: .running)
            TransitionEvent(id: .advance, from: .running, to: .finished)
        }
    }

    @Test
    func replaysThePathToEachSourceOnAFreshReference() async {
        var jobs: [Job] = []
        var checked: [Stage] = []
        let table = JobTable(makeJob: {
            let job = Job()
            jobs.append(job)
            return job
        }, advance: { job in
            job.visited.append(job.stage)
            switch job.stage {
            case .queued: job.stage = .running
            case .running: job.stage = .finished
            case .finished: break
            }
        }, check: { source in
            checked.append(source)
        })
        await #verifyTransitions(table)
        #expect(checked == [.finished, .queued, .running])
        #expect(jobs.map(\.visited) == [[.queued, .running, .finished], [.queued], [.queued, .running]])
    }

    @Test
    @MainActor
    func checksEachAwaitedPreparationStepBeforeReplayingTheRestOfThePath() async {
        var sent: [Stage] = []
        var checked: [Stage] = []
        let table = JobTable(advance: { job in
            await Task.yield()
            sent.append(job.stage)
            job.stage = .finished
        }, check: { source in
            checked.append(source)
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures.count == 3)
        #expect(failures.allSatisfy { $0.contains("\(\Job.stage): expected running, observed finished") })
        #expect(sent == [.queued, .queued, .queued])
        #expect(checked.isEmpty)
    }

    @Test
    func reportsTheBrokenPreparationStepAndContinuesWithFreshSubjects() async {
        var subjects = 0
        var sent: [Stage] = []
        var checked: [Stage] = []
        let table = JobTable(makeJob: {
            subjects += 1
            return Job()
        }, advance: { job in
            sent.append(job.stage)
            if job.stage == .queued { job.stage = .running }
        }, check: { source in
            checked.append(source)
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures.count == 2)
        #expect(failures.first?.contains("finished × advance → finished: Preparing 'finished' via running × advance") == true)
        #expect(failures.first?.contains("\(\Job.stage): expected finished, observed running") == true)
        #expect(subjects == 3)
        #expect(sent == [.queued, .running, .queued, .queued, .running])
        #expect(checked == [.queued])
    }

    @Test
    func aThrowingPreparationEventSkipsTheRestOfTheCell() async {
        enum Failure: Error { case cannotAdvance }
        var sent = 0
        var checked = 0
        let table = JobTable(advance: { _ in
            sent += 1
            throw Failure.cannotAdvance
        }, check: { _ in
            checked += 1
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures.count == 3)
        #expect(failures.allSatisfy { $0.contains("Sending queued × advance → running: cannotAdvance") })
        #expect(sent == 3)
        #expect(checked == 0)
    }

    @Test
    func anImplicitTransitionThatChangesStateSkipsItsResultAssertion() async {
        var checked: [Input] = []
        let table = SheetTable(send: { sheet, _ in
            sheet.isEditing = true
        }, check: { _, _, event in
            checked.append(event)
            return true
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures.count == 1)
        #expect(failures.first?.contains("After viewing × shrink → viewing: expected state 'viewing'. \(\Sheet.isEditing): expected false, observed true.") == true)
        #expect(checked == [.edit, .edit, .shrink])
    }

    @Test
    @MainActor
    func asyncVerificationReportsThrowingEventsAndFailedResultsInOrderOnTheCallingActor() async {
        enum Failure: Error { case rejected }

        let table = SheetTable(makeSheet: {
            await Task.yield()
            MainActor.preconditionIsolated()
            return Sheet(isEditing: false)
        }, send: { sheet, event in
            await Task.yield()
            MainActor.preconditionIsolated()
            if event == .shrink { throw Failure.rejected }
            sheet.isEditing = true
            sheet.requests += 1
            return sheet.requests
        }, check: { requests, _, _ in
            await Task.yield()
            MainActor.preconditionIsolated()
            return requests == 2
        })
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures == [
            "viewing × edit → editing: unexpected result 1.",
            "viewing × shrink → viewing: Sending viewing × shrink → viewing: rejected",
            "editing × shrink → editing: Sending editing × shrink → editing: rejected",
        ])
    }

    @Test
    @MainActor
    func awaitsAnAsyncResultCheckForASynchronousEventHandler() async {
        var checked: [Input] = []
        let table = SheetTable(send: { sheet, event in
            if event == .edit { sheet.isEditing = true }
        }, check: { _, _, event in
            await Task.yield()
            checked.append(event)
            return true
        })
        await #verifyTransitions(table)
        #expect(checked == [.edit, .shrink, .edit, .shrink])
    }

    @Test
    @MainActor
    func awaitsEachResultAssertionOnTheCallingActorAndContinuesAfterAnError() async {
        final class Session: CustomDebugStringConvertible {
            var editing = false
            var debugDescription: String { "Session(editing: \(editing))" }
        }
        enum Failure: Error { case rejected }

        final class SessionTable: TransitionTable {
            typealias EventID = Input

            var calls: [String] = []
            let initialStateID = Mode.viewing
            let fields = StateFields(\.editing)

            var states: some StateRows {
                TransitionState(id: .viewing, fields: false)
                TransitionState(id: .editing, fields: true)
            }

            var events: some EventColumns {
                TransitionEvent(id: .edit, from: .viewing, to: .editing)
            }

            nonisolated(nonsending) var initialSubject: Session {
                get async {
                    await Task.yield()
                    MainActor.preconditionIsolated()
                    calls.append("make")
                    return Session()
                }
            }

            nonisolated(nonsending) func perform(_ session: inout Session, _ event: Input) async -> Session {
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("send \(event)")
                if event == .edit { session.editing = true }
                return session
            }

            nonisolated(nonsending) func expect(_ session: Session, _ source: Mode, _ event: Input) async throws -> Bool {
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("check \(session.editing)")
                if source == .editing { throw Failure.rejected }
                return true
            }
        }
        let table = SessionTable()
        let failures = await verificationFailures {
            await #verifyTransitions(table)
        }
        #expect(failures == [
            "editing × edit → editing: actual Session(editing: true), comparison threw rejected.",
            "editing × shrink → editing: actual Session(editing: true), comparison threw rejected.",
        ])
        #expect(table.calls == [
            "make", "send edit", "check true",
            "make", "send shrink", "check false",
            "make", "send edit", "send edit", "check true",
            "make", "send edit", "send shrink", "check true",
        ])
    }
}
