//
//  SearchPlanExecutorMinimumTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanExecutor runtimes and ratings")
struct SearchPlanExecutorMinimumTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        self.dataSource = dataSource
        // 11:00 GMT is the same day in every time zone the tests run in.
        let now = NLSFixture.date(year: 2026).addingTimeInterval(11 * 60 * 60)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    @Test("a minimum runtime is sent with no maximum")
    func runtimeFloor() async throws {
        _ = try await executor.execute(SearchPlan(intent: .browse, runtimeMinMinutes: 121))

        let filter = try #require(dataSource.movieFilters.first)
        #expect(filter.runtimeMin == .seconds(121 * 60))
        #expect(filter.runtimeMax == nil)
    }

    @Test("a minimum runtime replaces the floor a maximum brings")
    func runtimeRange() async throws {
        _ = try await executor.execute(SearchPlan(intent: .browse, runtimeMinMinutes: 90, runtimeMaxMinutes: 120))

        let filter = try #require(dataSource.movieFilters.first)
        #expect(filter.runtimeMin == .seconds(90 * 60))
        #expect(filter.runtimeMax == .seconds(120 * 60))
    }

    @Test("a TV search takes a minimum runtime and rating")
    func tvFilter() async throws {
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1)]

        _ = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .tv, runtimeMinMinutes: 60, minRating: 8)
        )

        let filter = try #require(dataSource.lastTVFilter)
        #expect(filter.runtimeMin == .seconds(60 * 60))
        #expect(filter.voteAverageMin == 8)
        #expect(filter.voteCountMin == 200)
    }

    @Test("a runtime that is not above zero is ignored", arguments: [0, -5])
    func meaninglessRuntime(_ minutes: Int) async throws {
        _ = try await executor.execute(
            SearchPlan(intent: .browse, date: .exactYear(2020), runtimeMinMinutes: minutes)
        )

        #expect(dataSource.lastMovieFilter?.runtimeMin == nil)
        #expect(dataSource.movieRuntimeIDs.isEmpty)
    }

    @Test("a minimum rating needs enough votes to mean something")
    func voteFloor() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await executor.execute(SearchPlan(intent: .browse, minRating: 8))

        #expect(dataSource.lastMovieFilter?.voteAverageMin == 8)
        #expect(dataSource.lastMovieFilter?.voteCountMin == 200)
    }

    @Test("no minimum rating asks for no votes")
    func noVoteFloor() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await executor.execute(SearchPlan(intent: .browse, date: .exactYear(2020)))

        #expect(dataSource.lastMovieFilter?.voteCountMin == nil)
    }

    @Test("the votes are dropped with the rating they belong to")
    func voteFloorRelaxed() async throws {
        dataSource.discoverMoviesHandler = { $0.voteAverageMin == nil ? [NLSFixture.movie(id: 1)] : [] }

        let result = try await executor.execute(SearchPlan(intent: .browse, minRating: 9.9))

        #expect(result.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.voteCountMin == nil)
    }

    @Test("a niche search asks for fewer votes before it gives up what the prompt asks for")
    func fewerVotes() async throws {
        dataSource.discoverMoviesHandler = { ($0.voteCountMin ?? 0) <= 20 ? [NLSFixture.movie(id: 1)] : [] }

        let result = try await executor.execute(SearchPlan(intent: .browse, date: .decade(1930), minRating: 8))

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(result.movies.map(\.id) == [1])
        #expect(filter.voteCountMin == 20)
        #expect(filter.voteAverageMin == 8)
        #expect(filter.primaryReleaseYear == .between(start: 1930, end: 1939))
    }

    @Test("films in cinemas with a rating are those out in the last weeks")
    func nowPlayingWithRating() async throws {
        // "Now" is 1 June 2026.
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 2026), NLSFixture.movie(id: 2, year: 1994)]

        let result = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .movie, minRating: 7, list: .nowPlaying)
        )

        #expect(result.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .on(2026))
    }

    @Test("a film whose own runtime is outside the range is left out", arguments: [
        (SearchPlan(intent: .browse, runtimeMinMinutes: 121), [3, 4]),
        (SearchPlan(intent: .browse, runtimeMaxMinutes: 120), [1, 2]),
        (SearchPlan(intent: .browse, runtimeMinMinutes: 120, runtimeMaxMinutes: 121), [2, 3])
    ])
    func ownRuntime(_ plan: SearchPlan, ids: [Int]) async throws {
        // Discover matches the runtime of any translation, so it returns them all.
        // 5 has no runtime.
        dataSource.discoverMoviesResult = [1, 2, 3, 4, 5].map { NLSFixture.movie(id: $0) }
        dataSource.movieRuntimes = [
            1: .seconds(96 * 60), 2: .seconds(120 * 60), 3: .seconds(121 * 60), 4: .seconds(180 * 60)
        ]

        let result = try await executor.execute(plan)

        #expect(result.movies.map(\.id) == ids)
        #expect(!result.degradations.contains(.relaxedConstraints))
    }

    @Test("a runtime no film has is dropped, and the caller is told")
    func runtimeRelaxed() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.movieRuntimes = [1: .seconds(96 * 60)]

        let result = try await executor.execute(SearchPlan(intent: .browse, runtimeMinMinutes: 600))

        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations.contains(.relaxedConstraints))
        #expect(dataSource.lastMovieFilter?.runtimeMin == nil)
    }

    @Test("a search with no runtime asks for no film's runtime")
    func noRuntimeLookup() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await executor.execute(SearchPlan(intent: .browse, date: .exactYear(2020)))

        #expect(dataSource.movieRuntimeIDs.isEmpty)
    }

    @Test("a person the model gave as part of a title keeps the minimum runtime")
    func normalizedPlan() {
        let plan = SearchPlan(intent: .find, people: ["Tom Hanks"], runtimeMinMinutes: 121)

        #expect(SearchPlanExecutor.normalize(plan).runtimeMinMinutes == 121)
    }

    private func series(id: Int, voteAverage: Double, voteCount: Int) -> TVSeriesListItem {
        TVSeriesListItem(
            id: id, name: "Series", originalName: "Series", originalLanguage: "en", overview: "", genreIDs: [],
            originCountries: [], voteAverage: voteAverage, voteCount: voteCount
        )
    }

    @Test("a person's series need enough votes for their rating to count")
    func personTVSeriesVotes() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31)]
        dataSource.personTVCreditsResult = [
            series(id: 1, voteAverage: 10, voteCount: 1),
            series(id: 2, voteAverage: 8.5, voteCount: 4000)
        ]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Tom Hanks"], minRating: 8)
        )

        #expect(result.tvSeries.map(\.id) == [2])
    }

    @Test("a person's little-known series are still judged by their rating")
    func personTVSeriesFewVotes() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31)]
        dataSource.personTVCreditsResult = [
            series(id: 1, voteAverage: 10, voteCount: 1),
            series(id: 2, voteAverage: 8.6, voteCount: 150),
            series(id: 3, voteAverage: 3.1, voteCount: 90)
        ]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Tom Hanks"], minRating: 8)
        )

        #expect(result.tvSeries.map(\.id) == [2])
    }

}
