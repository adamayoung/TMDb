//
//  SearchPlanExecutorSimilarTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Titles like another title. Vote counts are the live ones from 2026-12-25.
///
@Suite("SearchPlanExecutor similar")
struct SearchPlanExecutorSimilarTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(dataSource: dataSource)
    }

    // MARK: - Which title is meant

    @Test("shows like a movie are TV series that share its genres and keywords")
    func tvSeriesLikeMovie() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 27205, title: "Inception", votes: 41138)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 9, name: "The Cruise", votes: 1)]
        dataSource.traitsResult = TitleTraits(genreIDs: [28, 878, 80], keywordIDs: [10051, 1566])
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 90802, name: "The Sandman")]

        let result = try await executor.execute(SearchPlan(intent: .similar, mediaType: .tv, title: "Inception"))

        #expect(result.tvSeries.map(\.id) == [90802])
        #expect(result.movies.isEmpty)
        #expect(result.degradations == [.similarityApproximated])
        #expect(result.interpretation == "Inception")
        #expect(dataSource.movieTraitsIDs == [27205])
        #expect(dataSource.recommendedTVSeriesIDs.isEmpty)

        let filter = try #require(dataSource.lastTVFilter)
        #expect(filter.genres == [10759, 80, 10765])
        #expect(filter.genresJoin == .or)
        #expect(filter.keywords == [10051, 1566])
        #expect(filter.keywordsJoin == .or)
        #expect(filter.includeAdult == false)
        #expect(dataSource.lastTVSort == .voteCount(descending: true))
    }

    @Test("movies like a TV series are movies that share its genres and keywords")
    func moviesLikeTVSeries() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 559_969, title: "El Camino", votes: 5000)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad", votes: 19406)]
        dataSource.traitsResult = TitleTraits(genreIDs: [18, 10765], keywordIDs: [2231])
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 111, title: "Scarface")]

        let result = try await executor.execute(
            SearchPlan(intent: .similar, mediaType: .movie, title: "Breaking Bad")
        )

        #expect(result.movies.map(\.id) == [111])
        #expect(result.tvSeries.isEmpty)
        #expect(result.degradations == [.similarityApproximated])
        #expect(dataSource.tvSeriesTraitsIDs == [1396])

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.genres == [18, 14, 878])
        #expect(filter.genresJoin == .or)
        #expect(filter.keywords == [2231])
        #expect(filter.keywordsJoin == .or)
        #expect(filter.includeAdult == false)
        #expect(dataSource.lastMovieSort == .voteCount(descending: true))
    }

    @Test("a known title of the kind asked for is kept when the other kind is better known")
    func preferredKind() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 275, title: "Fargo", votes: 9749)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 60622, name: "Fargo", votes: 3596)]
        dataSource.recommendedTVSeriesResult = [NLSFixture.tvSeries(id: 1)]
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 2)]

        let shows = try await executor.execute(SearchPlan(intent: .similar, mediaType: .tv, title: "Fargo"))
        let either = try await executor.execute(SearchPlan(intent: .similar, title: "Fargo"))

        #expect(shows.tvSeries.map(\.id) == [1])
        #expect(shows.degradations.isEmpty)
        #expect(either.movies.map(\.id) == [2])
    }

    @Test("the show in front of a title says which one is meant", arguments: [
        "movies like the show Fargo", "I loved the show Fargo, any movies like it?"
    ])
    func titleOfStatedKind(_ prompt: String) async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 275, title: "Fargo", votes: 9749)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 60622, name: "Fargo", votes: 3596)]
        let plan = try #require(SimilarPrompt(prompt)?.plan)

        let result = try await executor.execute(plan)

        #expect(dataSource.tvSeriesTraitsIDs == [60622])
        #expect(result.degradations == [.similarityApproximated])
    }

    @Test("an obscure title of the kind asked for gives way to a far better-known one")
    func obscurePreferredKind() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 61, title: "Stranger Things", votes: 86)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 66732, name: "Stranger Things", votes: 22369)]

        _ = try await executor.execute(SearchPlan(intent: .similar, mediaType: .movie, title: "Stranger Things"))

        #expect(dataSource.tvSeriesTraitsIDs == [66732])
        #expect(dataSource.recommendedMoviesIDs.isEmpty)
    }

    // MARK: - Across kinds

    @Test("results that share more genres come first, then the best known")
    func rankedBySharedGenres() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad", votes: 19406)]
        dataSource.traitsResult = TitleTraits(genreIDs: [18, 80], keywordIDs: [2231])
        dataSource.discoverMoviesPages = [
            1: [NLSFixture.movie(id: 1, genreIDs: [18]), NLSFixture.movie(id: 2, genreIDs: [80, 18])],
            2: [NLSFixture.movie(id: 3, genreIDs: [80]), NLSFixture.movie(id: 2, genreIDs: [80, 18])],
            3: [NLSFixture.movie(id: 4, genreIDs: [18, 80])],
            4: [NLSFixture.movie(id: 5, genreIDs: [18, 80])]
        ]

        let result = try await executor.execute(
            SearchPlan(intent: .similar, mediaType: .movie, title: "Breaking Bad")
        )

        #expect(result.movies.map(\.id) == [2, 4, 1, 3])
    }

    @Test("a date filters the titles found across kinds")
    func datedAcrossKinds() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 27205, title: "Inception", votes: 41138)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad", votes: 19406)]
        dataSource.traitsResult = TitleTraits(genreIDs: [80], keywordIDs: [2231])

        _ = try await executor.execute(
            SearchPlan(intent: .similar, mediaType: .tv, title: "Inception", date: .decade(1990))
        )
        _ = try await executor.execute(
            SearchPlan(intent: .similar, mediaType: .movie, title: "Breaking Bad", date: .decade(1990))
        )

        #expect(dataSource.lastTVFilter?.firstAirDateMin == executor.startOfYear(1990))
        #expect(dataSource.lastTVFilter?.firstAirDateMax == executor.endOfYear(1999))
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .between(start: 1990, end: 1999))
    }

    @Test("genres alone are used when nothing shares a keyword")
    func withoutSharedKeyword() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 27205, title: "Inception", votes: 41138)]
        dataSource.traitsResult = TitleTraits(genreIDs: [80], keywordIDs: [1])
        dataSource.discoverTVSeriesHandler = { filter, _ in
            filter.keywords == nil ? [NLSFixture.tvSeries(id: 7)] : []
        }

        let result = try await executor.execute(SearchPlan(intent: .similar, mediaType: .tv, title: "Inception"))

        #expect(result.tvSeries.map(\.id) == [7])
        #expect(dataSource.lastTVFilter?.genres == [80])
    }

    @Test("a genre TV does not have is left out, and with no keywords either nothing is asked for")
    func withoutEquivalentGenre() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 138_843, title: "The Conjuring", votes: 12000)]
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 7)]
        let plan = SearchPlan(intent: .similar, mediaType: .tv, title: "The Conjuring")

        dataSource.traitsResult = TitleTraits(genreIDs: [27, 53], keywordIDs: [10224])
        let byKeyword = try await executor.execute(plan)
        #expect(byKeyword.tvSeries.map(\.id) == [7])
        #expect(dataSource.lastTVFilter?.genres == nil)

        let requests = dataSource.tvFilters.count
        dataSource.traitsResult = TitleTraits(genreIDs: [27, 53], keywordIDs: [])
        let byNothing = try await executor.execute(plan)
        #expect(byNothing.tvSeries.isEmpty)
        #expect(dataSource.tvFilters.count == requests)
    }

    // MARK: - Dates

    @Test("a date reads up to three pages of recommendations")
    func datedPages() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 949, title: "Heat", votes: 9072)]
        dataSource.recommendedMoviesPages = [
            1: [NLSFixture.movie(id: 1, year: 1985), NLSFixture.movie(id: 2, year: 2001)],
            2: [NLSFixture.movie(id: 1, year: 1985), NLSFixture.movie(id: 3, year: 1986)],
            3: [NLSFixture.movie(id: 4, year: 1987)],
            4: [NLSFixture.movie(id: 5, year: 1988)]
        ]

        let result = try await executor.execute(SearchPlan(intent: .similar, title: "Heat", date: .decade(1980)))

        #expect(result.movies.map(\.id) == [1, 3, 4])
        #expect(dataSource.recommendedMoviesPageNumbers == [1, 2, 3])
    }

    @Test("no more pages are read once there are enough results, or without a date")
    func enoughOnFirstPage() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 949, title: "Heat", votes: 9072)]
        dataSource.recommendedMoviesPages = [
            1: (1 ... 20).map { NLSFixture.movie(id: $0, year: 1985) },
            2: [NLSFixture.movie(id: 21, year: 1985)]
        ]

        _ = try await executor.execute(SearchPlan(intent: .similar, title: "Heat", date: .decade(1980)))
        #expect(dataSource.recommendedMoviesPageNumbers == [1])

        dataSource.recommendedMoviesPages = [1: [NLSFixture.movie(id: 1)], 2: [NLSFixture.movie(id: 2)]]
        let undated = try await executor.execute(SearchPlan(intent: .similar, title: "Heat"))
        #expect(undated.movies.map(\.id) == [1])
        #expect(dataSource.recommendedMoviesPageNumbers == [1, 1])
    }

    // MARK: - "Something Like"

    @Test("a title that starts with Something Like is found")
    func somethingLikeTitle() async throws {
        dataSource.searchAllResult = ([NLSFixture.movie(id: 5, title: "Something Like Summer")], [], [])

        let result = try await executor.execute(SearchPlan(intent: .find, title: "Something Like Summer"))

        #expect(result.movies.map(\.id) == [5])
        #expect(dataSource.searchMoviesQueries.isEmpty)
    }

    @Test("Something Like The Matrix is about The Matrix when no title has that name")
    func somethingLikeNoTitle() async throws {
        dataSource.searchAllResult = ([NLSFixture.movie(id: 5, title: "Some Matrix Thing")], [], [])
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 603, title: "The Matrix", votes: 29621)]
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 604)]

        let result = try await executor.execute(SearchPlan(intent: .find, title: "Something Like The Matrix"))

        #expect(result.movies.map(\.id) == [604])
        #expect(result.interpretation == "The Matrix")
        #expect(dataSource.recommendedMoviesIDs == [603])
    }

    @Test("Something Like the show Dark is read as any other similar prompt")
    func somethingLikeTheShow() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 70523, name: "Dark", votes: 8108)]
        dataSource.recommendedTVSeriesResult = [NLSFixture.tvSeries(id: 1)]

        let result = try await executor.execute(SearchPlan(intent: .find, title: "Something Like the show Dark"))

        #expect(result.tvSeries.map(\.id) == [1])
        #expect(result.interpretation == "Dark")
    }

}
