//
//  CopierTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct CopierTests {
    @Test
    func startsPoweredOff() {
        #expect(Copier().state == .off)
    }

    @Test(arguments: [Copier.Event.copyFinished, .pressStop, .outOfPaper])
    private func returnsToIdleWhenCopyingFinishesOrIsInterrupted(_ event: Copier.Event) throws {
        var copier = Copier()
        try verifyTransitions {
            Event { copier.handle(.powerOn) } expect: { try #require(copier.state == .idle) }
            Event { copier.handle(.pressCopy) } expect: { try #require(copier.state == .copying) }
            Event { copier.handle(event) } expect: { try #require(copier.state == .idle) }
        }
    }

    @Test
    func openingThenClosingTheTrayReturnsTheCopierToIdle() throws {
        var copier = Copier()
        try verifyTransitions {
            Event { copier.handle(.powerOn) } expect: { try #require(copier.state == .idle) }
            Event { copier.handle(.openTray) } expect: { try #require(copier.state == .replacingPaper) }
            Event { copier.handle(.closeTray) } expect: { try #require(copier.state == .idle) }
        }
    }

    @Test(arguments: [(Copier.Event.pressSettings, Copier.State.configuring), (.pressCopy, .copying)])
    private func openingTheTrayDuringSetupOrCopyingStartsPaperReplacement(_ buttonPress: Copier.Event, _ expectedState: Copier.State) throws {
        var copier = Copier()
        try verifyTransitions {
            Event { copier.handle(.powerOn) } expect: { try #require(copier.state == .idle) }
            Event { copier.handle(buttonPress) } expect: { try #require(copier.state == expectedState) }
            Event { copier.handle(.openTray) } expect: { try #require(copier.state == .replacingPaper) }
        }
    }

    @Test
    func copyingCanResumeAfterPaperRunsOutAndTheTrayIsRefilled() throws {
        var copier = Copier()
        try verifyTransitions {
            Event { copier.handle(.powerOn) } expect: { try #require(copier.state == .idle) }
            Event { copier.handle(.pressSettings) } expect: { try #require(copier.state == .configuring) }
            Event { copier.handle(.pressCopy) } expect: { try #require(copier.state == .copying) }
            Event { copier.handle(.outOfPaper) } expect: { try #require(copier.state == .idle) }
            Event { copier.handle(.openTray) } expect: { try #require(copier.state == .replacingPaper) }
            Event { copier.handle(.closeTray) } expect: { try #require(copier.state == .idle) }
            Event { copier.handle(.pressCopy) } expect: { try #require(copier.state == .copying) }
            Event { copier.handle(.copyFinished) } expect: { try #require(copier.state == .idle) }
        }
    }
}

private struct Copier {
    private(set) var state = State.off

    mutating func handle(_ event: Event) {
        switch event {
        case .powerOn:
            if state == .off { state = .idle }
        case .pressSettings:
            if state == .idle { state = .configuring }
        case .pressCopy:
            if state == .idle || state == .configuring { state = .copying }
        case .copyFinished, .pressStop, .outOfPaper:
            if state == .copying { state = .idle }
        case .openTray:
            if state == .idle || state == .configuring || state == .copying { state = .replacingPaper }
        case .closeTray:
            if state == .replacingPaper { state = .idle }
        }
    }
}

extension Copier {
    enum State: Equatable {
        case off, idle, configuring, copying, replacingPaper
    }

    enum Event {
        case powerOn, pressSettings, pressCopy, copyFinished, pressStop, outOfPaper, openTray, closeTray
    }
}
