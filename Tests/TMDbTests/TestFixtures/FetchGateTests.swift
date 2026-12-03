//
//  FetchGateTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing

@Suite
struct FetchGateTests {

    @Test("wait returns once the gate is opened")
    func waitReturnsOnceOpened() async {
        let gate = FetchGate()
        let waiter = Task {
            await gate.wait()
        }

        await gate.waitUntilEntered(atLeast: 1)
        await gate.open()
        await waiter.value

        #expect(await gate.enteredCount == 1)
    }

    @Test("wait returns immediately when the gate is already open")
    func waitReturnsImmediatelyWhenOpen() async {
        let gate = FetchGate()
        await gate.open()

        await gate.wait()

        #expect(await gate.enteredCount == 1)
    }

    @Test("wait on a gate nobody opens records an issue and returns at its deadline")
    func waitOnUnopenedGateRecordsIssueAtDeadline() async {
        let gate = FetchGate()

        await withKnownIssue {
            await gate.wait(within: .milliseconds(50))
        }

        #expect(await gate.enteredCount == 1)
    }

    @Test("open releases a waiter before its deadline without recording an issue")
    func openBeforeDeadlineRecordsNoIssue() async throws {
        let gate = FetchGate()
        let waiter = Task {
            await gate.wait(within: .milliseconds(200))
        }

        await gate.waitUntilEntered(atLeast: 1)
        await gate.open()
        await waiter.value

        // Outlive the cancelled deadline: had it still fired, it would record an
        // issue here and fail this test.
        try await Task.sleep(for: .milliseconds(400))
    }

}
