//
//  SearchPlanExecutorFilteredListTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Plans for a list that also ask for something TMDb's lists cannot do. The on-device
/// model makes them for "best movies of the 80s" (issue #648).
///
@Suite("SearchPlanExecutor filtered lists")
struct SearchPlanExecutorFilteredListTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
        dataSource.movieGenresResult = [NLSFixture.genre(id: 27, name: "Horror")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 2)]
        dataSource.curatedTVSeriesResult = [NLSFixture.tvSeries(id: 3)]
    }

    private static let kinds: [SearchPlan.ListKind?] = [nil, .popular, .topRated]

    @Test("a date is used", arguments: kinds)
    func date(kind: SearchPlan.ListKind?) async throws {
        let result = try await executor.execute(SearchPlan(intent: .list, date: .decade(1980), list: kind))

        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations.isEmpty)
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.releaseDateMin != nil || filter.primaryReleaseYear != nil)
    }

    @Test("a genre is used", arguments: kinds)
    func genre(kind: SearchPlan.ListKind?) async throws {
        let result = try await executor.execute(SearchPlan(intent: .list, genres: ["horror"], list: kind))

        #expect(result.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.genres == [27])
    }

    @Test("a rating is used", arguments: [nil, SearchPlan.ListKind.popular])
    func rating(kind: SearchPlan.ListKind?) async throws {
        let result = try await executor.execute(SearchPlan(intent: .list, minRating: 8, list: kind))

        #expect(result.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.voteAverageMin == 8)
    }

    @Test("a mood is used", arguments: kinds)
    func mood(kind: SearchPlan.ListKind?) async throws {
        let result = try await executor.execute(SearchPlan(intent: .list, moodTerm: "scary", list: kind))

        #expect(result.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.genres?.contains(27) == true)
    }

    @Test("the top rated of a genre are its highly rated films")
    func topRated() async throws {
        _ = try await executor.execute(SearchPlan(intent: .list, genres: ["horror"], list: .topRated))

        #expect(dataSource.lastMovieFilter?.voteAverageMin == 7)
    }

    @Test("a list that asks for nothing else is TMDb's own", arguments: [
        SearchPlan(intent: .list, mediaType: .movie, list: .topRated),
        SearchPlan(intent: .list, mediaType: .movie, minRating: 7, list: .topRated),
        SearchPlan(intent: .list, mediaType: .movie, list: .popular)
    ])
    func plain(plan: SearchPlan) async throws {
        #expect(try await executor.execute(plan).movies.map(\.id) == [2])
    }

    @Test("a list of people takes no filter")
    func people() async throws {
        dataSource.popularPeopleResult = [NLSFixture.person(id: 4)]

        let result = try await executor.execute(
            SearchPlan(intent: .list, mediaType: .person, genres: ["horror"], list: .popular)
        )

        #expect(result.people.map(\.id) == [4])
    }

}
