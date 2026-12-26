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
    private let search = MockSearchService()
    private let collections = MockCollectionService()

    private var dataSource: LiveNaturalLanguageSearchDataSource {
        LiveNaturalLanguageSearchDataSource(
            discover: MockDiscoverService(),
            search: search,
            genres: MockGenreService(),
            movies: movies,
            tvSeries: MockTVSeriesService(),
            people: MockPersonService(),
            trending: MockTrendingService(),
            collections: collections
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

    @Test("collections are searched for by name")
    func searchCollections() async throws {
        let found = try await dataSource.searchCollections(query: "James Bond")

        #expect(found == CollectionPageableList.sample.results)
        #expect(search.searchCollectionsCalls.map(\.query) == ["James Bond"])
    }

    @Test("a collection's films are the ones in its details")
    func collectionMovies() async throws {
        let films = try await dataSource.movies(inCollection: 645)

        #expect(films == Collection.sample.parts)
        #expect(collections.detailsCalls.map(\.collectionID) == [645])
    }

    @Test("a collection TMDb no longer has does not fail the search")
    func deletedCollection() async throws {
        collections.detailsResult = .failure(.notFound())

        #expect(try await dataSource.movies(inCollection: 645).isEmpty)
    }

}
