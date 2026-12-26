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

    @Test("a year in brackets picks the release from that year")
    func bracketedYearPicksRelease() async throws {
        dataSource.searchMoviesHandler = { query in
            query == "Ghostbusters"
                ? [
                    NLSFixture.movie(id: 620, title: "Ghostbusters", year: 1984, votes: 9000),
                    NLSFixture.movie(id: 43074, title: "Ghostbusters", year: 2016, votes: 6000)
                ]
                : []
        }

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Ghostbusters (2016)"))

        #expect(dataSource.searchMoviesQueries == ["Ghostbusters (2016)", "Ghostbusters"])
        #expect(dataSource.movieCreditsIDs == [43074])
    }

    @Test("a cast question with a year after the title picks the release from that year")
    func castDatePicksRelease() async throws {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 438_631, title: "Dune", year: 2021, votes: 13000),
            NLSFixture.movie(id: 841, title: "Dune", year: 1984, votes: 3000)
        ]

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Dune", date: .exactYear(1984)))

        #expect(dataSource.movieCreditsIDs == [841])
    }

    @Test("a crew question with a decade after the title picks the release from that decade")
    func crewDecadePicksRelease() async throws {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 268, title: "Batman", year: 1989, votes: 9000),
            NLSFixture.movie(id: 2661, title: "Batman", year: 1966, votes: 900)
        ]

        _ = try await executor.execute(
            SearchPlan(intent: .crewRole, title: "Batman", crewRole: "Director", date: .decade(1960))
        )

        #expect(dataSource.movieCreditsIDs == [2661])
    }

    @Test("a date that matches no release falls back to the title alone")
    func unmatchedDateStillResolves() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 578, title: "Jaws", year: 1975, votes: 12000)]

        _ = try await executor.execute(SearchPlan(intent: .castOf, title: "Jaws", date: .exactYear(1999)))

        #expect(dataSource.movieCreditsIDs == [578])
    }

    @Test("a date on a similar plan filters the recommendations, not the title")
    func similarDateDoesNotPickRelease() async throws {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 348, title: "Alien", year: 1979, votes: 15000),
            NLSFixture.movie(id: 9, title: "Alien", year: 1985, votes: 2)
        ]
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 679, title: "Aliens", year: 1986)]

        let result = try await executor.execute(
            SearchPlan(intent: .similar, title: "Alien", date: .decade(1980))
        )

        #expect(Set(dataSource.recommendedMoviesIDs) == [348])
        #expect(result.movies.map(\.id) == [679])
    }

}
