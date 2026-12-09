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

    private struct SheetTable: TransitionTable {
        typealias EventID = Input

        var initialState = Mode.viewing
        let fields = TransitionStateFields(
            Mode.self, TransitionStateField("Editing", \Sheet.isEditing), TransitionStateField("Requests", \Sheet.requests)
        )
        var additionalEvents: [TransitionEvent<Input, Mode>] = []

        var states: some StateRows {
            TransitionState(.viewing, matching: .value(false), .any)
            TransitionState(.editing, matching: .value(true), .any)
        }

        var events: some EventColumns {
            TransitionEvent(.edit, from: .viewing, to: .editing)
            additionalEvents
        }
    }

    @Test
    func runsExplicitAndImplicitTransitionsOnIndependentSubjects() {
        var cells: [String] = []
        #verifyTransitions(SheetTable(), initial: { Sheet(isEditing: false) }, perform: { sheet, event in
            sheet.requests += 1
            if event == .edit { sheet.isEditing = true }
            return sheet.requests
        }, expect: { requests, source, event in
            cells.append("\(source) \(event)")
            return requests == (source == .viewing ? 1 : 2)
        })
        #expect(cells == ["viewing edit", "viewing shrink", "editing edit", "editing shrink"])
    }

    @Test
    func aFailedResultComparisonReportsTheCellAndContinues() {
        var checked: [Input] = []
        let failures = verificationFailures {
            #verifyTransitions(SheetTable(), initial: { Sheet(isEditing: false) }, perform: { sheet, event in
                if event == .edit { sheet.isEditing = true }
                return sheet.isEditing
            }, expect: { result, _, event in
                checked.append(event)
                return result
            })
        }
        #expect(failures == ["viewing × shrink → viewing: unexpected result false."])
        #expect(checked == [.edit, .shrink, .edit, .shrink])
    }

    @Test
    func invalidRulesFailBeforePreparingAnySubject() {
        let table = SheetTable(additionalEvents: [
            TransitionEvent(.shrink, from: .editing, to: .viewing),
            TransitionEvent(.shrink, from: .editing, to: .editing),
        ])
        var prepared = 0
        var performed = 0
        let failures = verificationFailures {
            #verifyTransitions(table, initial: {
                prepared += 1
                return Sheet(isEditing: false)
            }, perform: { _, _ in performed += 1 })
        }
        #expect(failures == ["Invalid transition table: Transitions R2 and R3 both match state 'editing' and event 'shrink'."])
        #expect(prepared == 0)
        #expect(performed == 0)
    }

    @Test
    func anUnreachableStateStopsVerificationBeforeCreatingAnySubject() {
        var created = 0
        var sent: [Input] = []
        let failures = verificationFailures {
            #verifyTransitions(SheetTable(initialState: .editing), initial: {
                created += 1
                return Sheet(isEditing: true)
            }, perform: { _, event in sent.append(event) })
        }
        #expect(failures == ["Invalid transition table: State 'viewing' is unreachable from the initial state 'editing'."])
        #expect(created == 0)
        #expect(sent.isEmpty)
    }

    @Test
    func checksTheInitialStateAgainBeforeEachCell() {
        var created = 0
        var sent: [Input] = []
        let failures = verificationFailures {
            #verifyTransitions(SheetTable(), initial: {
                created += 1
                return Sheet(isEditing: created > 1)
            }, perform: { sheet, event in
                sent.append(event)
                if event == .edit { sheet.isEditing = true }
            })
        }
        #expect(failures.count == 3)
        #expect(failures.allSatisfy { $0.contains("expected state 'viewing'. Editing: expected false, observed true.") })
        #expect(created == 4)
        #expect(sent == [.edit])
    }

    private enum Stage: CaseIterable { case finished, queued, running }
    private enum JobEvent: CaseIterable { case advance }
    private final class Job {
        var stage = Stage.queued
        var visited: [Stage] = []
    }

    private struct JobTable: TransitionTable {
        typealias EventID = JobEvent

        let initialState = Stage.queued
        let fields = TransitionStateFields(Stage.self, TransitionStateField("Stage", \Job.stage))

        var states: some StateRows {
            for stage in Stage.allCases { TransitionState(stage, stage) }
        }

        var events: some EventColumns {
            TransitionEvent(.advance, from: .queued, to: .running)
            TransitionEvent(.advance, from: .running, to: .finished)
        }
    }

    @Test
    func replaysThePathToEachSourceOnAFreshReference() {
        var jobs: [Job] = []
        var checked: [Stage] = []
        #verifyTransitions(JobTable(), initial: {
            let job = Job()
            jobs.append(job)
            return job
        }, perform: { job, _ in
            job.visited.append(job.stage)
            switch job.stage {
            case .queued: job.stage = .running
            case .running: job.stage = .finished
            case .finished: break
            }
        }, expect: { _, source, _ in
            checked.append(source)
            return true
        })
        #expect(checked == [.finished, .queued, .running])
        #expect(jobs.map(\.visited) == [[.queued, .running, .finished], [.queued], [.queued, .running]])
    }

    @Test
    @MainActor
    func checksEachAwaitedPreparationStepBeforeReplayingTheRestOfThePath() async {
        var sent: [Stage] = []
        var checked: [Stage] = []
        let failures = await verificationFailures {
            await #verifyTransitions(JobTable(), initial: { Job() }, perform: { job, _ in
                await Task.yield()
                sent.append(job.stage)
                job.stage = .finished
            }, expect: { _, source, _ in
                checked.append(source)
                return true
            })
        }
        #expect(failures.count == 3)
        #expect(failures.allSatisfy { $0.contains("Stage: expected running, observed finished") })
        #expect(sent == [.queued, .queued, .queued])
        #expect(checked.isEmpty)
    }

    @Test
    func reportsTheBrokenPreparationStepAndContinuesWithFreshSubjects() {
        var subjects = 0
        var sent: [Stage] = []
        var checked: [Stage] = []
        let failures = verificationFailures {
            #verifyTransitions(JobTable(), initial: {
                subjects += 1
                return Job()
            }, perform: { job, _ in
                sent.append(job.stage)
                if job.stage == .queued { job.stage = .running }
            }, expect: { _, source, _ in
                checked.append(source)
                return true
            })
        }
        #expect(failures.count == 2)
        #expect(failures.first?.contains("finished × advance → finished: Preparing 'finished' via running × advance") == true)
        #expect(failures.first?.contains("Stage: expected finished, observed running") == true)
        #expect(subjects == 3)
        #expect(sent == [.queued, .running, .queued, .queued, .running])
        #expect(checked == [.queued])
    }

    @Test
    func aThrowingPreparationEventSkipsTheRestOfTheCell() {
        enum Failure: Error { case cannotAdvance }
        var sent = 0
        var checked = 0
        let failures = verificationFailures {
            #verifyTransitions(JobTable(), initial: { Job() }, perform: { _, _ in
                sent += 1
                throw Failure.cannotAdvance
            }, expect: { _, _, _ in
                checked += 1
                return true
            })
        }
        #expect(failures.count == 3)
        #expect(failures.allSatisfy { $0.contains("Sending queued × advance → running: cannotAdvance") })
        #expect(sent == 3)
        #expect(checked == 0)
    }

    @Test
    func anImplicitTransitionThatChangesStateSkipsItsResultAssertion() {
        var checked: [Input] = []
        let failures = verificationFailures {
            #verifyTransitions(SheetTable(), initial: { Sheet(isEditing: false) }, perform: { sheet, _ in
                sheet.isEditing = true
            }, expect: { _, _, event in
                checked.append(event)
                return true
            })
        }
        #expect(failures.count == 1)
        #expect(failures.first?.contains("After viewing × shrink → viewing: expected state 'viewing'. Editing: expected false, observed true.") == true)
        #expect(checked == [.edit, .edit, .shrink])
    }

    @Test
    @MainActor
    func asyncVerificationReportsThrowingEventsAndFailedResultsInOrderOnTheCallingActor() async {
        enum Failure: Error { case rejected }

        let failures = await verificationFailures {
            await #verifyTransitions(SheetTable(), initial: {
                await Task.yield()
                MainActor.preconditionIsolated()
                return Sheet(isEditing: false)
            }, perform: { sheet, event in
                await Task.yield()
                MainActor.preconditionIsolated()
                if event == .shrink { throw Failure.rejected }
                sheet.isEditing = true
                sheet.requests += 1
                return sheet.requests
            }, expect: { requests, _, _ in
                await Task.yield()
                MainActor.preconditionIsolated()
                return requests == 2
            })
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
        await #verifyTransitions(SheetTable(), initial: { Sheet(isEditing: false) }, perform: { sheet, event in
            if event == .edit { sheet.isEditing = true }
        }, expect: { _, _, event in
            await Task.yield()
            checked.append(event)
            return true
        })
        #expect(checked == [.edit, .shrink, .edit, .shrink])
    }

    @Test
    @MainActor
    func awaitsEachResultAssertionOnTheCallingActorAndContinuesAfterAnError() async {
        final class Session {
            var editing = false
        }
        enum Failure: Error { case rejected }

        struct SessionTable: TransitionTable {
            typealias EventID = Input

            let initialState = Mode.viewing
            let fields = TransitionStateFields(Mode.self, TransitionStateField("Editing", \Session.editing))

            var states: some StateRows {
                TransitionState(.viewing, false)
                TransitionState(.editing, true)
            }

            var events: some EventColumns {
                TransitionEvent(.edit, from: .viewing, to: .editing)
            }
        }
        var calls: [String] = []
        let failures = await verificationFailures {
            await #verifyTransitions(SessionTable(), initial: {
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("make")
                return Session()
            }, perform: { session, event in
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("send \(event)")
                if event == .edit { session.editing = true }
                return session
            }, expect: { session, source, _ in
                await Task.yield()
                MainActor.preconditionIsolated()
                calls.append("check \(session.editing)")
                if source == .editing { throw Failure.rejected }
                return true
            })
        }
        #expect(failures == ["editing × edit → editing: rejected", "editing × shrink → editing: rejected"])
        #expect(calls == [
            "make", "send edit", "check true",
            "make", "send shrink", "check false",
            "make", "send edit", "send edit", "check true",
            "make", "send edit", "send shrink", "check true",
        ])
    }
}
