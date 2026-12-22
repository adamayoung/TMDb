//
//  SearchPlanExecutorGenreTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanExecutor (genre resolution)")
struct SearchPlanExecutorGenreTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1)]
        self.dataSource = dataSource
        self.executor = SearchPlanExecutor(dataSource: dataSource)
    }

    @Test("a mood resolves its English genres when TMDb's genre names are translated")
    func moodResolvesOnNonEnglishClient() async throws {
        dataSource.movieGenresResult = [
            NLSFixture.genre(id: 35, name: "Comédie"),
            NLSFixture.genre(id: 10751, name: "Familial")
        ]

        let result = try await executor.execute(SearchPlan(intent: .mood, moodTerm: "feel-good"))

        #expect(dataSource.lastMovieFilter?.genres == [35, 10751])
        #expect(result.degradations == [.moodApproximated("feel-good")])
    }

    @Test("a translated genre name still resolves through TMDb's genre list")
    func translatedNameResolvesByLookup() async throws {
        dataSource.movieGenresResult = [NLSFixture.genre(id: 35, name: "Comédie")]

        let result = try await executor.execute(SearchPlan(intent: .browse, genres: ["comédie"]))

        #expect(dataSource.lastMovieFilter?.genres == [35])
        #expect(result.degradations.isEmpty)
    }

    @Test(
        "a movie genre name maps to TMDb's combined TV genre on a TV plan",
        arguments: [
            ("Science Fiction", 10765),
            ("sci-fi", 10765),
            ("Fantasy", 10765),
            ("Action", 10759),
            ("Adventure", 10759),
            ("War", 10768)
        ]
    )
    func movieGenreMapsToTVGenre(name: String, expectedID: Genre.ID) async throws {
        let result = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .tv, genres: [name])
        )

        #expect(dataSource.lastTVFilter?.genres == [expectedID])
        #expect(result.degradations.isEmpty)
    }

    @Test(
        "a genre with no TV equivalent is reported as unresolved on a TV plan",
        arguments: ["Horror", "Thriller", "Romance", "History", "Music", "TV Movie"]
    )
    func genreWithoutTVEquivalentIsUnresolved(name: String) async throws {
        dataSource.tvSeriesGenresResult = [NLSFixture.genre(id: 18, name: "Drama")]

        let result = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .tv, genres: [name], minRating: 7)
        )

        #expect(dataSource.lastTVFilter?.genres == nil)
        #expect(result.degradations.contains(.unresolvedGenre(name)))
    }

    @Test("a TV-only genre is reported as unresolved on a movie plan")
    func tvOnlyGenreIsUnresolvedForMovies() async throws {
        let result = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .movie, genres: ["Reality"], minRating: 7)
        )

        #expect(dataSource.lastMovieFilter?.genres == nil)
        #expect(result.degradations.contains(.unresolvedGenre("Reality")))
    }

    @Test("two names for the same TMDb genre are sent once")
    func namesSharingAnIDAreDeduplicated() async throws {
        _ = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .tv, genres: ["Science Fiction", "Fantasy"])
        )

        #expect(dataSource.lastTVFilter?.genres == [10765])
    }

    @Test(
        "every movie genre TMDb lists in English resolves without the genre list",
        arguments: [
            ("Action", 28), ("Adventure", 12), ("Animation", 16), ("Comedy", 35),
            ("Crime", 80), ("Documentary", 99), ("Drama", 18), ("Family", 10751),
            ("Fantasy", 14), ("History", 36), ("Horror", 27), ("Music", 10402),
            ("Mystery", 9648), ("Romance", 10749), ("Science Fiction", 878),
            ("TV Movie", 10770), ("Thriller", 53), ("War", 10752), ("Western", 37)
        ]
    )
    func movieGenreTable(name: String, expectedID: Genre.ID) async throws {
        _ = try await executor.execute(SearchPlan(intent: .browse, genres: [name]))

        #expect(dataSource.lastMovieFilter?.genres == [expectedID])
    }

    @Test(
        "every TV genre TMDb lists in English resolves without the genre list",
        arguments: [
            ("Action & Adventure", 10759), ("Animation", 16), ("Comedy", 35),
            ("Crime", 80), ("Documentary", 99), ("Drama", 18), ("Family", 10751),
            ("Kids", 10762), ("Mystery", 9648), ("News", 10763), ("Reality", 10764),
            ("Sci-Fi & Fantasy", 10765), ("Soap", 10766), ("Talk", 10767),
            ("War & Politics", 10768), ("Western", 37)
        ]
    )
    func tvGenreTable(name: String, expectedID: Genre.ID) async throws {
        _ = try await executor.execute(
            SearchPlan(intent: .browse, mediaType: .tv, genres: [name])
        )

        #expect(dataSource.lastTVFilter?.genres == [expectedID])
    }

}
