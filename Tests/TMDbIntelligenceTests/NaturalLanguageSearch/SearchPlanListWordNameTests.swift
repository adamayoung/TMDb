//
//  SearchPlanListWordNameTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "popular Marvel movies" and "upcoming French films": a list word beside a name
/// that is not a person's, or beside a nationality.
///
@Suite("List words with a studio, a title or a nationality")
struct SearchPlanListWordNameTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99, title: "Popular")]
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    private func search(_ prompt: String) async throws -> NaturalLanguageSearchResult {
        let plan = try #require(planner.confidentPlan(for: prompt))
        return try await executor.execute(plan, prompt: prompt)
    }

    @Test("a nationality beside a list word filters by it", arguments: [
        ("popular French movies", SearchPlan(intent: .browse, originalLanguage: "fr", list: .popular)),
        ("popular french movies", SearchPlan(intent: .browse, originalLanguage: "fr", list: .popular)),
        ("upcoming Korean films", SearchPlan(intent: .browse, originalLanguage: "ko", list: .upcoming)),
        ("popular British tv shows", SearchPlan(intent: .browse, mediaType: .tv, originCountry: "GB", list: .popular))
    ])
    func nationality(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a studio beside a list word is still a studio", arguments: [
        "popular Marvel movies", "most popular Marvel movies"
    ])
    func studio(_ prompt: String) async throws {
        stubMarvel(year: 2020)

        let result = try await search(prompt)

        #expect(result.movies.count == 6)
        #expect(dataSource.lastMovieFilter?.companies == [420])
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    @Test("a list word about a date narrows a studio's or a nationality's films", arguments: [
        "upcoming Marvel movies", "upcoming French movies"
    ])
    func upcoming(_ prompt: String) async throws {
        stubMarvel(year: 2027)

        let result = try await search(prompt)

        #expect(result.movies.count == 6)
        #expect(!result.degradations.contains(.relaxedConstraints))
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .from(2026))
        #expect(dataSource.lastMovieFilter?.releaseDateMin != nil)
    }

    @Test("a studio of series, which have fewer votes, is still one beside a list word")
    func seriesStudio() async throws {
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 178, name: "Netflix")]
        dataSource.discoverTVSeriesResult = (0 ..< 6).map { NLSFixture.tvSeries(id: 200 + $0, votes: 516) }

        let result = try await search("trending Netflix shows")

        #expect(result.tvSeries.count == 6)
        #expect(dataSource.lastTVFilter?.companies == [178])
    }

    @Test("a list word about a date narrows a nationality's series")
    func upcomingSeries() async throws {
        dataSource.discoverTVSeriesResult = [
            NLSFixture.tvSeries(id: 1, year: 2020),
            NLSFixture.tvSeries(id: 2, year: 2027)
        ]

        let result = try await search("upcoming British tv shows")

        #expect(result.tvSeries.map(\.id) == [2])
        #expect(dataSource.lastTVFilter?.firstAirDateMin != nil)
    }

    @Test("a year beside upcoming series leaves only the rest of that year")
    func upcomingSeriesThisYear() async throws {
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 2, year: 2027)]

        _ = try await search("upcoming British tv shows this year")

        let filter = try #require(dataSource.lastTVFilter)
        let start = try #require(filter.firstAirDateMin)
        let end = try #require(filter.firstAirDateMax)
        #expect(filter.firstAirDateYear == nil)
        // "Now" is midnight in UTC, so west of it tomorrow is that same day.
        #expect(start >= NLSFixture.date(year: 2026))
        #expect(end < NLSFixture.date(year: 2027))
    }

    @Test("series on now are asked for by the date of their episodes", arguments: [
        ("British tv shows airing today", 0.0), ("British tv shows now playing", 6.0)
    ])
    func seriesOnNow(_ prompt: String, days: Double) async throws {
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1, year: 1985)]

        let result = try await search(prompt)

        #expect(result.tvSeries.map(\.id) == [1])
        #expect(!result.degradations.contains(.relaxedConstraints))
        let filter = try #require(dataSource.lastTVFilter)
        let start = try #require(filter.airDateMin)
        #expect(filter.airDateMax == start.addingTimeInterval(days * 86400))
    }

    @Test("a well-known title beside a list word is still the title")
    func title() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 7, name: "Harry Potter", popularity: 0.04)]
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 1, title: "Harry Potter and the Goblet of Fire", year: 2005, votes: 22000),
            NLSFixture.movie(id: 2, title: "Harry Potter and the Cursed Child", year: 2028)
        ]

        #expect(try await search("popular Harry Potter movies").movies.map(\.id) == [1, 2])
        #expect(try await search("upcoming Harry Potter movies").movies.map(\.id) == [2])
    }

    @Test("a word nobody knows as a name leaves the list")
    func obscureName() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 7, name: "Arthur Weekend", popularity: 0.2)]
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Weekend Away", votes: 90)]

        #expect(try await search("popular Weekend movies").movies.map(\.id) == [99])
    }

    @Test("somebody obscure with a word for a name leaves the list")
    func obscureWholeName() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 7, name: "Weekend", popularity: 0.2)]

        #expect(try await search("popular Weekend movies").movies.map(\.id) == [99])
    }

    private func stubMarvel(year: Int) {
        dataSource.searchPeopleResult = [
            NLSFixture.person(id: 7, name: "Elizabeth Marvel", knownFor: "Acting", popularity: 5.2)
        ]
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 420, name: "Marvel Studios")]
        dataSource.discoverMoviesResult = (0 ..< 6).map {
            NLSFixture.movie(id: 100 + $0, title: "Film", year: year, votes: 40000)
        }
    }

}
