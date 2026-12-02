//
//  Eventually.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

/// Re-reads a value until a condition holds or a time budget runs out, then
/// returns the last value read.
///
/// TMDb's v4 list writes are not read-after-write consistent: a `details` read
/// issued straight after a successful `clear` (or add, or comment) can still
/// return the old state for a few seconds. Asserting once races the API, so a
/// read-back polls here first.
///
/// This never softens the assertion. When the budget runs out the last value is
/// returned unchanged, so the caller's `#expect` still fails on a genuine
/// regression. The first read happens immediately and the happy path costs no
/// extra time; the integration suites are serialised on `.integrationGate`, so
/// keep any budget passed here small.
///
/// - Parameters:
///   - timeout: How long to keep polling after the first read.
///   - pollInterval: How long to wait between reads.
///   - read: Reads the current value.
///   - condition: The state the caller expects to converge on.
///
/// - Returns: The first value that satisfies `condition`, or the last value
///   read when the budget runs out.
func eventually<T>(
    timeout: Duration = .seconds(20),
    pollInterval: Duration = .seconds(1),
    _ read: () async throws -> T,
    until condition: (T) -> Bool
) async throws -> T {
    let clock = ContinuousClock()
    let deadline = clock.now.advanced(by: timeout)

    var value = try await read()
    while !condition(value), clock.now < deadline {
        try await Task.sleep(for: pollInterval)
        value = try await read()
    }

    return value
}
