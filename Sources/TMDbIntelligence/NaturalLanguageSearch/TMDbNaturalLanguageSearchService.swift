//
//  TMDbNaturalLanguageSearchService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The default ``NaturalLanguageSearchService`` implementation.
///
/// It composes a ``SearchPlanGenerating`` planner — deterministic-first, with
/// Foundation Models as an evidence-gated fallback — with a deterministic
/// executor. When the language-model fallback rejects a prompt (a guardrail
/// violation, a refusal, or a decoding failure) it falls back to a literal text
/// search so legitimate queries are not dead-ended.
///
final class TMDbNaturalLanguageSearchService: NaturalLanguageSearchService {

    private let planner: any SearchPlanGenerating
    private let executor: SearchPlanExecutor
    private let dataSource: any NaturalLanguageSearchDataSource
    private let literalFallbackEnabled: Bool
    private let resultLimit: Int

    init(
        planner: some SearchPlanGenerating,
        executor: SearchPlanExecutor,
        dataSource: some NaturalLanguageSearchDataSource,
        literalFallbackEnabled: Bool = true,
        resultLimit: Int = 20
    ) {
        self.planner = planner
        self.executor = executor
        self.dataSource = dataSource
        self.literalFallbackEnabled = literalFallbackEnabled
        self.resultLimit = resultLimit
    }

    var availability: NaturalLanguageSearchAvailability {
        planner.availability
    }

    func plan(for prompt: String) async throws(NaturalLanguageSearchError) -> SearchPlan {
        do {
            try ensureAvailable()
            return try await planner.plan(for: prompt)
        } catch let error as NaturalLanguageSearchError {
            throw error
        } catch is CancellationError {
            throw .cancelled
        } catch {
            throw .planningFailed(underlying: error)
        }
    }

    func search(
        matching prompt: String
    ) async throws(NaturalLanguageSearchError) -> NaturalLanguageSearchResult {
        do {
            try ensureAvailable()

            let plan: SearchPlan
            do {
                plan = try await planner.plan(for: prompt)
            } catch let error as NaturalLanguageSearchError where canFallBack(from: error) {
                return try await literalSearch(for: prompt, after: error)
            }

            return try await executor.execute(plan, prompt: prompt)
        } catch let error as NaturalLanguageSearchError {
            throw error
        } catch is CancellationError {
            throw .cancelled
        } catch TMDbError.cancelled {
            // Distinguishes "the caller withdrew" from "TMDb failed". MUST stay
            // above the `as TMDbError` arm below, which matches every TMDbError
            // including `.cancelled` — reversed, a cancelled search would report
            // as `.searchFailed(.cancelled)`. Reversing it is a compile error
            // ("case will never be executed"), so this ordering is enforced.
            throw .cancelled
        } catch let error as TMDbError {
            // Raised by the TMDb service calls behind `executor.execute` and behind
            // the literal-search fallback. The prompt was understood; it is the
            // request that failed, so reporting a planning failure here would hide
            // a retryable condition such as a rate limit.
            throw .searchFailed(error)
        } catch {
            throw .planningFailed(underlying: error)
        }
    }

}

extension TMDbNaturalLanguageSearchService {

    private func ensureAvailable() throws {
        if case .unavailable(let reason) = planner.availability {
            throw NaturalLanguageSearchError.modelUnavailable(reason)
        }
    }

    private func canFallBack(from error: NaturalLanguageSearchError) -> Bool {
        guard literalFallbackEnabled else {
            return false
        }
        switch error {
        case .guardrailViolation, .refused, .planningFailed:
            return true
        case .modelUnavailable, .outOfScope, .unsupportedLanguage, .rateLimited:
            return false
        case .cancelled:
            // Falling back would issue fresh searches on a task the caller has
            // already abandoned — doing the very work they cancelled.
            return false
        case .searchFailed:
            // The TMDb request just failed; the fallback issues more requests
            // against the same API, and under a 429 that worsens the limit we
            // have already hit. Keeps the fallback-failure path terminal.
            return false
        }
    }

    private func literalSearch(
        for prompt: String,
        after error: NaturalLanguageSearchError
    ) async throws -> NaturalLanguageSearchResult {
        let found = try await dataSource.searchAll(query: prompt)

        var degradations: [SearchDegradation] = [.planRejectedUsedLiteralSearch]
        if case .refused(let explanation) = error, let explanation {
            degradations.append(.refusalExplained(explanation))
        }

        return NaturalLanguageSearchResult(
            interpretation: prompt,
            movies: Array(found.movies.prefix(resultLimit)),
            tvSeries: Array(found.tvSeries.prefix(resultLimit)),
            people: Array(found.people.prefix(resultLimit)),
            degradations: degradations
        )
    }

}
