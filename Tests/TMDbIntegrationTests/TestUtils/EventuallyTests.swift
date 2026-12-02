//
//  EventuallyTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Testing

/// Offline coverage of the ``eventually(timeout:pollInterval:_:until:)`` helper.
@Suite
struct EventuallyTests {

    @Test("returns after one read when the condition already holds")
    func returnsImmediatelyWhenConditionHolds() async throws {
        let counter = ReadCounter()

        let value = try await eventually(pollInterval: .milliseconds(1)) {
            await counter.next()
        } until: { $0 >= 1 }

        #expect(value == 1)
        #expect(await counter.count == 1)
    }

    @Test("polls until the condition holds")
    func pollsUntilConditionHolds() async throws {
        let counter = ReadCounter()

        let value = try await eventually(pollInterval: .milliseconds(1)) {
            await counter.next()
        } until: { $0 >= 3 }

        #expect(value == 3)
        #expect(await counter.count == 3)
    }

    @Test("returns the last value read when the budget runs out")
    func returnsLastValueWhenBudgetRunsOut() async throws {
        let counter = ReadCounter()

        let value = try await eventually(
            timeout: .milliseconds(50),
            pollInterval: .milliseconds(5)
        ) {
            await counter.next()
        } until: { _ in false }

        let reads = await counter.count
        #expect(value == reads)
        #expect(value > 1)
    }

}

private actor ReadCounter {

    private(set) var count = 0

    func next() -> Int {
        count += 1
        return count
    }

}
