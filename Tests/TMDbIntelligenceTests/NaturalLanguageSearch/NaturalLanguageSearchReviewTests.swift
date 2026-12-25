//
//  NaturalLanguageSearchReviewTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanExecutor (review coverage)")
struct SearchPlanExecutorReviewTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    @Test("byPerson with an unresolvable sole person degrades instead of a broad discover")
    func byPersonAllUnresolvedDegrades() async throws {
        dataSource.searchPeopleResult = []
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99)]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Nobody"]))

        #expect(result.degradations.contains(.unresolvedPerson("Nobody")))
        #expect(result.degradations.contains(.underspecified))
        #expect(dataSource.lastMovieFilter == nil) // no unconstrained discover was issued
        #expect(dataSource.lastCuratedMovieKind == .popular)
    }

    @Test("a TV byPerson plan with an unresolvable person degrades to popular TV series")
    func tvByPersonUnresolvedDegradesToTVSeries() async throws {
        dataSource.searchPeopleResult = []
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99)]
        dataSource.curatedTVSeriesResult = [NLSFixture.tvSeries(id: 7)]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Nobody"])
        )

        #expect(result.tvSeries.map(\.id) == [7])
        #expect(result.movies.isEmpty)
        #expect(dataSource.lastCuratedTVKind == .popular)
        #expect(result.degradations == [.unresolvedPerson("Nobody"), .underspecified])
    }

    @Test("a TV mood plan whose genres do not exist for TV degrades to popular TV series")
    func tvMoodUnresolvedDegradesToTVSeries() async throws {
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99)]
        dataSource.curatedTVSeriesResult = [NLSFixture.tvSeries(id: 7)]

        let result = try await executor.execute(
            SearchPlan(intent: .mood, mediaType: .tv, moodTerm: "scary")
        )

        #expect(result.tvSeries.map(\.id) == [7])
        #expect(result.movies.isEmpty)
        #expect(result.degradations.contains(.unresolvedGenre("Horror")))
        #expect(result.degradations.contains(.underspecified))
    }

    @Test("thisYear, lastYear and recent resolve to the right bounds")
    func thisYearAndRecentBounds() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await executor.execute(SearchPlan(intent: .browse, date: .thisYear))
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .on(2026))

        _ = try await executor.execute(SearchPlan(intent: .browse, date: .lastYear))
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .on(2025))

        _ = try await executor.execute(SearchPlan(intent: .browse, date: .recent))
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .between(start: 2025, end: 2026))
    }

    @Test("byPerson with a crew role populates withCrew, not withCast")
    func byPersonCrewRole() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 42)]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Spielberg"], crewRole: "Director")
        )

        #expect(dataSource.lastMovieFilter?.withCrew == [42])
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    @Test("a movie-only genre is dropped on a TV plan")
    func movieGenreDroppedOnTVPlan() async throws {
        dataSource.movieGenresResult = [NLSFixture.genre(id: 27, name: "Horror")]
        dataSource.tvSeriesGenresResult = [NLSFixture.genre(id: 18, name: "Drama")]
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1)]

        let result = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .tv, genres: ["Horror"], minRating: 7)
        )

        #expect(dataSource.lastTVFilter?.genres == nil)
        #expect(result.degradations.contains(.unresolvedGenre("Horror")))
    }

    @Test("TV similar applies a year window in code")
    func tvSimilarYearWindow() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1, name: "GoT")]
        dataSource.recommendedTVSeriesResult = [
            NLSFixture.tvSeries(id: 10, name: "In Range", year: 2015),
            NLSFixture.tvSeries(id: 11, name: "Too Old", year: 1999)
        ]

        let result = try await executor.execute(
            SearchPlan(intent: .similar, mediaType: .tv, title: "GoT", date: .decade(2010))
        )

        #expect(result.tvSeries.map(\.id) == [10])
    }

    @Test("an incoherent list plan ignores the irrelevant title operand")
    func incoherentListIgnoresTitle() async throws {
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 1)]

        let result = try await executor.execute(
            SearchPlan(intent: .list, mediaType: .movie, title: "Some Movie", list: .popular)
        )

        #expect(dataSource.lastCuratedMovieKind == .popular)
        #expect(result.movies.map(\.id) == [1])
    }

    @Test("castOf deduplicates a person appearing twice in the cast")
    func castOfDeduplicates() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Dune")]
        dataSource.movieCreditsResult = ShowCredits(
            id: 1,
            cast: [
                NLSFixture.castMember(id: 10, name: "Actor", order: 0),
                NLSFixture.castMember(id: 10, name: "Actor", order: 1)
            ],
            crew: []
        )

        let result = try await executor.execute(
            SearchPlan(intent: .castOf, mediaType: .movie, title: "Dune")
        )

        #expect(result.people.map(\.id) == [10])
    }

    @Test("find returns movies, TV series, and people for a bare query")
    func findReturnsAllTypes() async throws {
        dataSource.searchAllResult = (
            [NLSFixture.movie(id: 1, title: "Fight Club")],
            [NLSFixture.tvSeries(id: 2, name: "Some Show")],
            [NLSFixture.person(id: 3, name: "Some Person")]
        )

        let result = try await executor.execute(SearchPlan(intent: .find, title: "Fight Club"))

        #expect(result.movies.map(\.id) == [1])
        #expect(result.tvSeries.map(\.id) == [2])
        #expect(result.people.map(\.id) == [3])
        #expect(dataSource.searchAllQueries == ["Fight Club"])
    }

    @Test("a find plan with people is repaired to byPerson")
    func findWithPeopleIsCoercedToByPerson() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 42)]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        // The model often mislabels "Brad Pitt movies" as `find` with no title but
        // still fills `people`.
        _ = try await executor.execute(
            SearchPlan(intent: .find, mediaType: .movie, people: ["Brad Pitt"])
        )

        #expect(dataSource.lastMovieFilter?.withCast == [42])
    }

    @Test("normalize keeps a clean titled find (invented cast ignored)")
    func normalizeKeepsTitledFind() {
        // A bare-title find may carry an invented cast not named in the title; keep find.
        let plan = SearchPlan(intent: .find, title: "Fight Club", people: ["Brad Pitt"])
        #expect(SearchPlanExecutor.normalize(plan).intent == .find)
    }

    @Test("normalize coerces a junk title that echoes the person")
    func normalizeCoercesJunkTitleWithPerson() {
        // The model often dumps the whole prompt into title for person queries.
        let plan = SearchPlan(
            intent: .find,
            title: "popular films bruce willis has been in",
            people: ["Bruce Willis"]
        )
        #expect(SearchPlanExecutor.normalize(plan).intent == .byPerson)
    }

    @Test("normalize leaves a plan without people untouched")
    func normalizeNoOp() {
        let plan = SearchPlan(intent: .find, title: "Inception")
        #expect(SearchPlanExecutor.normalize(plan).intent == .find)
    }

    @Test("an invented zero runtime is dropped from the filter")
    func sanitizesZeroRuntime() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 42)]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .movie, people: ["X"], runtimeMaxMinutes: 0, minRating: 0)
        )

        #expect(dataSource.lastMovieFilter?.runtimeMax == nil)
        #expect(dataSource.lastMovieFilter?.voteAverageMin == nil)
    }

    @Test("find with no title returns empty without calling search")
    func findEmptyTitleReturnsEmpty() async throws {
        let result = try await executor.execute(SearchPlan(intent: .find))

        #expect(result.movies.isEmpty)
        #expect(result.tvSeries.isEmpty)
        #expect(result.people.isEmpty)
        #expect(dataSource.searchAllQueries.isEmpty)
    }

    @Test("find narrows to a single bucket when a media type is given")
    func findNarrowsByMediaType() async throws {
        dataSource.searchAllResult = (
            [NLSFixture.movie(id: 1)],
            [NLSFixture.tvSeries(id: 2, name: "Breaking Bad")],
            [NLSFixture.person(id: 3)]
        )

        let tv = try await executor.execute(
            SearchPlan(intent: .find, mediaType: .tv, title: "Breaking Bad")
        )
        #expect(tv.tvSeries.map(\.id) == [2])
        #expect(tv.movies.isEmpty)
        #expect(tv.people.isEmpty)

        let people = try await executor.execute(
            SearchPlan(intent: .find, mediaType: .person, title: "Tom Hanks")
        )
        #expect(people.people.map(\.id) == [3])
        #expect(people.movies.isEmpty)
        #expect(people.tvSeries.isEmpty)
    }

}

@Suite("TMDbNaturalLanguageSearchService (review coverage)")
struct TMDbNaturalLanguageSearchServiceReviewTests {

    let planner = MockSearchPlanGenerator()
    let dataSource = MockNaturalLanguageSearchDataSource()

    private func makeService() -> TMDbNaturalLanguageSearchService {
        TMDbNaturalLanguageSearchService(
            planner: planner,
            executor: SearchPlanExecutor(dataSource: dataSource),
            dataSource: dataSource
        )
    }

    @Test("unsupported language is rethrown and not rescued by the fallback")
    func unsupportedLanguageRethrown() async throws {
        planner.planError = .unsupportedLanguage

        await #expect(throws: NaturalLanguageSearchError.unsupportedLanguage) {
            try await makeService().search(matching: "x")
        }
        #expect(dataSource.searchAllQueries.isEmpty)
    }

    @Test("a decoding planning failure falls back to a literal search")
    func planningFailedFallsBack() async throws {
        planner.planError = .planningFailed(underlying: nil)
        dataSource.searchAllResult = ([NLSFixture.movie(id: 1)], [], [])

        let result = try await makeService().search(matching: "x")

        #expect(result.degradations.contains(.planRejectedUsedLiteralSearch))
        #expect(result.movies.map(\.id) == [1])
    }

}
