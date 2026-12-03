//
//  FetchGate.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing

///
/// Holds a fetch open until the test explicitly releases it.
///
/// Interleaving tests must not depend on a `Task.sleep` being "long enough" —
/// that is flaky on loaded CI. A gate holds the race window open until `open()`
/// is called, making the interleaving deterministic.
///
package actor FetchGate {

    private var isOpen = false
    private var waiters: [Int: Waiter] = [:]
    private var nextWaiterID = 0
    private var entered = 0

    private struct Waiter {
        let continuation: CheckedContinuation<Void, Never>
        let deadline: Task<Void, Never>
    }

    package init() {}

    /// The number of fetches that have reached the gate.
    package var enteredCount: Int {
        entered
    }

    ///
    /// Suspends the caller until ``open()`` is called, or the deadline passes.
    /// Returns immediately once open.
    ///
    /// The deadline exists so that a test which forgets to call ``open()`` — or
    /// fails before reaching it — fails with a message instead of hanging the
    /// suite: the parked continuation does not respond to cancellation, so
    /// `.timeLimit` alone cannot break it. On expiry this records an issue and
    /// returns, letting the gated work run on.
    ///
    /// - Important: By the time the deadline releases a caller the test has
    ///   already failed, and the gated work then runs against whatever state the
    ///   test left behind. Treat any later failure in the same test as a knock-on
    ///   of the recorded issue, not a separate fault.
    ///
    package func wait(
        within timeout: Duration = .seconds(30),
        sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        entered += 1
        if isOpen {
            return
        }

        let id = nextWaiterID
        nextWaiterID += 1

        await withCheckedContinuation { continuation in
            let deadline = Task {
                try? await Task.sleep(for: timeout)
                guard !Task.isCancelled else {
                    return
                }

                self.expire(id, after: timeout, sourceLocation: sourceLocation)
            }

            waiters[id] = Waiter(continuation: continuation, deadline: deadline)
        }
    }

    /// Releases every parked caller in arrival order, and lets subsequent callers
    /// straight through.
    package func open() {
        isOpen = true
        let pending = waiters.sorted { $0.key < $1.key }.map(\.value)
        waiters.removeAll()
        for waiter in pending {
            waiter.deadline.cancel()
            waiter.continuation.resume()
        }
    }

    private func expire(_ id: Int, after timeout: Duration, sourceLocation: SourceLocation) {
        guard let waiter = waiters.removeValue(forKey: id) else {
            return
        }

        Issue.record(
            "A fetch waited \(timeout) at the gate and nobody opened it. Did the test forget to call open()?",
            sourceLocation: sourceLocation
        )
        waiter.continuation.resume()
    }

    /// Parks callers arriving from now on. Already-released callers are unaffected.
    ///
    /// Lets a test prime a cache through an open gate and then hold a later fetch
    /// open, without needing a second store.
    package func close() {
        isOpen = false
    }

    ///
    /// Suspends until at least `count` fetches have reached the gate, or the
    /// deadline passes.
    ///
    /// The deadline matters: the regressions these tests exist to catch are ones
    /// where an expected fetch never starts. An unbounded wait would turn such a
    /// regression into a CI job timeout with no diagnostic, which is far worse
    /// than a failed assertion. On expiry this records an issue and returns, so
    /// the caller's own expectations fail with a real message.
    ///
    /// - Important: Because this *returns* on expiry rather than throwing, a
    ///   caller that depends on the ordering it establishes must re-check
    ///   ``enteredCount`` before continuing. Falling through regardless can park
    ///   the test itself on the gate it was about to open.
    ///
    package func waitUntilEntered(
        atLeast count: Int,
        within timeout: Duration = .seconds(10),
        sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        let deadline = ContinuousClock.now + timeout

        while entered < count {
            guard ContinuousClock.now < deadline else {
                Issue.record(
                    """
                    Only \(entered) of \(count) fetches reached the gate within \
                    \(timeout). The fetch that was expected to start never did.
                    """,
                    sourceLocation: sourceLocation
                )

                return
            }

            await Task.yield()
        }
    }

}
