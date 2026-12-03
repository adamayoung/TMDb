//
//  MockSearchPlanGenerator.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

final class MockSearchPlanGenerator: SearchPlanGenerating, @unchecked Sendable {

    private let lock = NSLock()
    private var storage = Storage()

    private struct Storage {
        var availability: NaturalLanguageSearchAvailability = .available
        var planResult = SearchPlan(intent: .list, mediaType: .movie, list: .popular)
        var planError: NaturalLanguageSearchError?
        var planUntypedError: (any Error)?
        var planCalls: [String] = []
    }

    var availability: NaturalLanguageSearchAvailability {
        get { withLock { $0.availability } }
        set { withLock { $0.availability = newValue } }
    }

    var planResult: SearchPlan {
        get { withLock { $0.planResult } }
        set { withLock { $0.planResult = newValue } }
    }

    var planError: NaturalLanguageSearchError? {
        get { withLock { $0.planError } }
        set { withLock { $0.planError = newValue } }
    }

    /// An untyped error to throw instead, for exercising the arms that classify
    /// errors the planner did not wrap — a bare `CancellationError`, say.
    var planUntypedError: (any Error)? {
        get { withLock { $0.planUntypedError } }
        set { withLock { $0.planUntypedError = newValue } }
    }

    var planCalls: [String] {
        withLock { $0.planCalls }
    }

    func plan(for prompt: String) async throws -> SearchPlan {
        let (untypedError, error, result) = withLock { storage in
            storage.planCalls.append(prompt)
            return (storage.planUntypedError, storage.planError, storage.planResult)
        }

        if let untypedError {
            throw untypedError
        }
        if let error {
            throw error
        }
        return result
    }

    private func withLock<R>(_ body: (inout Storage) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&storage)
    }

}
