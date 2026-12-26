//
//  LiveNaturalLanguageSearchDataSourceTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence
import TMDbTesting

@Suite("LiveNaturalLanguageSearchDataSource")
struct LiveNaturalLanguageSearchDataSourceTests {

    private let movies = MockMovieService()

    private var dataSource: LiveNaturalLanguageSearchDataSource {
        LiveNaturalLanguageSearchDataSource(
            discover: MockDiscoverService(),
            search: MockSearchService(),
            genres: MockGenreService(),
            movies: movies,
            tvSeries: MockTVSeriesService(),
            people: MockPersonService(),
            trending: MockTrendingService()
        )
    }

    @Test("a movie's runtime is the one in its details")
    func runtime() async throws {
        movies.detailsResult = .success(Movie(id: 1, title: "Heat", runtime: .seconds(170 * 60)))

        #expect(try await dataSource.runtime(ofMovie: 1) == .seconds(170 * 60))
    }

    @Test("a movie TMDb no longer has does not fail the search")
    func runtimeOfDeletedMovie() async throws {
        movies.detailsResult = .failure(.notFound())

        #expect(try await dataSource.runtime(ofMovie: 1) == nil)
    }

    @Test("any other failure is passed on")
    func runtimeFailure() async {
        movies.detailsResult = .failure(.unauthorised())

        await #expect(throws: TMDbError.unauthorised()) {
            try await dataSource.runtime(ofMovie: 1)
        }
    }

}
