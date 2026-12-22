//
//  SearchPlanExecutorTitleYearTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "Blade Runner 2049" and "Dune 2021" look the same in a prompt, so the planner
/// keeps the year in the title and the executor finds out which it was.
///
@Suite("SearchPlanExecutor title years")
struct SearchPlanExecutorTitleYearTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(dataSource: dataSource)
    }

    @Test("a title that resolves with its year is searched once")
    func titleWithYearResolves() async throws {
        dataSource.searchMoviesHandler = { _ in [NLSFixture.movie(id: 1, title: "Blade Runner 2049", year: 2017)] }

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Blade Runner 2049"))

        #expect(dataSource.searchMoviesQueries == ["Blade Runner 2049"])
        #expect(dataSource.movieCreditsIDs == [1])
    }

    @Test("a year that finds nothing picks the release from that year")
    func yearPicksRelease() async throws {
        dataSource.searchMoviesHandler = { query in
            query == "Dune"
                ? [NLSFixture.movie(id: 2021, title: "Dune", year: 2021), NLSFixture.movie(
                    id: 1984,
                    title: "Dune",
                    year: 1984
                )]
                : []
        }

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Dune 1984"))

        #expect(dataSource.searchMoviesQueries == ["Dune 1984", "Dune"])
        #expect(dataSource.movieCreditsIDs == [1984])
    }

    @Test("an exact title without the year beats an unrelated match with it")
    func exactTitleBeatsUnrelatedMatch() async throws {
        dataSource.searchMoviesHandler = { query in
            query == "Dune"
                ? [NLSFixture.movie(id: 1984, title: "Dune", year: 1984)]
                : [NLSFixture.movie(id: 7, title: "An Icon 1942–1984", year: 2017)]
        }

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Dune 1984"))

        #expect(dataSource.movieCreditsIDs == [1984])
    }

    @Test("a close match with the year is kept when nothing matches exactly without it")
    func closeMatchWithYearIsKept() async throws {
        dataSource.searchMoviesHandler = { query in
            query == "Godzilla"
                ? [NLSFixture.movie(id: 2, title: "Godzilla vs. Megaguirus", year: 2000)]
                : [NLSFixture.movie(id: 1, title: "Godzilla 2000: Millennium", year: 1999)]
        }

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Godzilla 2000"))

        #expect(dataSource.movieCreditsIDs == [1])
    }

    @Test("an exact match ignores punctuation around words", arguments: [
        ("Once Upon a Time in... Hollywood", "Once Upon a Time in Hollywood", true),
        ("Mamma Mia!", "mamma mia", true),
        ("What's Up, Doc?", "What’s Up, Doc", true),
        ("The Man from U.N.C.L.E.", "The Man from U.N.C.L.E", true),
        ("Mamma Mia! Here We Go Again", "Mamma Mia!", false),
        ("!!!", "?", false)
    ])
    func exactMatchPunctuation(_ title: String, query: String, isExact: Bool) {
        let score = SearchPlanExecutor.matchScore(title: title, query: query, popularity: 5)
        #expect((score > 5) == isExact)
    }

    @Test("a year that matches no release falls back to the title alone")
    func unmatchedYearStillResolves() async throws {
        dataSource.searchMoviesHandler = { query in
            query == "Dune" ? [NLSFixture.movie(id: 1, title: "Dune", year: 2021)] : []
        }

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Dune 2020"))

        #expect(dataSource.movieCreditsIDs == [1])
    }

    @Test("a title that is only a year is not stripped to nothing")
    func yearOnlyTitle() async throws {
        dataSource.searchMoviesHandler = { _ in [] }

        let result = try await executor.execute(SearchPlan(intent: .castOf, title: "1917"))

        #expect(dataSource.searchMoviesQueries == ["1917"])
        #expect(result.people.isEmpty)
    }

}
