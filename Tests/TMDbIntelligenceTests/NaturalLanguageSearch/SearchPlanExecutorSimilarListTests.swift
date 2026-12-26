//
//  SearchPlanExecutorSimilarListTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Titles like another title, narrowed by a list word: "upcoming movies like Dune".
/// The day is 1 June 2026.
///
@Suite("SearchPlanExecutor list words in similar plans")
struct SearchPlanExecutorSimilarListTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(
            dataSource: dataSource,
            now: { NLSFixture.date(year: 2026).addingTimeInterval(11 * 60 * 60) }
        )
    }

    init() {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 438_631, title: "Dune", votes: 14000)]
        dataSource.traitsResult = TitleTraits(genreIDs: [878, 12], keywordIDs: [818])
    }

    private func plan(
        _ list: SearchPlan.ListKind,
        mediaType: SearchPlan.MediaType = .movie,
        date: SearchPlan.RelativeDate? = nil
    ) -> SearchPlan {
        SearchPlan(intent: .similar, mediaType: mediaType, title: "Dune", date: date, list: list)
    }

    // MARK: - Popular

    @Test("popular and trending put TMDb's recommendations in order of popularity", arguments: [
        SearchPlan.ListKind.popular, .trending, .trendingThisWeek
    ])
    func popularOrder(_ list: SearchPlan.ListKind) async throws {
        dataSource.recommendedMoviesResult = [
            NLSFixture.movie(id: 1, popularity: 5), NLSFixture.movie(id: 2),
            NLSFixture.movie(id: 3, popularity: 9), NLSFixture.movie(id: 4, popularity: 5)
        ]

        let result = try await executor.execute(plan(list))

        #expect(result.movies.map(\.id) == [3, 1, 4, 2])
        #expect(result.degradations.isEmpty)
        #expect(dataSource.recommendedMoviesPageNumbers == [1])
    }

    @Test("without a list word TMDb's order is kept")
    func plainOrder() async throws {
        dataSource.recommendedMoviesResult = [
            NLSFixture.movie(id: 1, popularity: 5), NLSFixture.movie(id: 3, popularity: 9)
        ]

        let result = try await executor.execute(SearchPlan(intent: .similar, title: "Dune"))

        #expect(result.movies.map(\.id) == [1, 3])
    }

    @Test("popular orders the closest titles of the other kind, and does not choose them")
    func popularAcrossKinds() async throws {
        dataSource.discoverTVSeriesHandler = { _, page in
            page > 1 ? [] : [
                NLSFixture.tvSeries(id: 1, genreIDs: [10765], popularity: 500),
                NLSFixture.tvSeries(id: 2, genreIDs: [10765, 10759], popularity: 1),
                NLSFixture.tvSeries(id: 3, genreIDs: [10765, 10759], popularity: 2)
            ]
        }
        let executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 2)

        let result = try await executor.execute(plan(.popular, mediaType: .tv))

        #expect(result.tvSeries.map(\.id) == [3, 2])
        #expect(result.degradations == [.similarityApproximated])
    }

    // MARK: - Movies by release date

    @Test("upcoming asks discover for movies that share genres and keywords and are not out yet")
    func upcomingMovies() async throws {
        dataSource.discoverMoviesResult = [
            NLSFixture.movie(id: 1, genreIDs: [878], year: 2027),
            NLSFixture.movie(id: 2, genreIDs: [878, 12], year: 2028),
            NLSFixture.movie(id: 3, genreIDs: [878, 12], year: 2020)
        ]

        let result = try await executor.execute(plan(.upcoming))

        #expect(result.movies.map(\.id) == [2, 1])
        #expect(result.degradations == [.similarityApproximated])
        #expect(result.interpretation == "Dune")
        #expect(dataSource.movieTraitsIDs == [438_631])
        #expect(dataSource.recommendedMoviesIDs.isEmpty)

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.keywords == [818])
        #expect(filter.keywordsJoin == .or)
        #expect(filter.genresJoin == .or)
        #expect(filter.primaryReleaseYear == .from(2026))
        #expect(filter.releaseDateMin == executor.day(fromToday: 1))
        #expect(filter.releaseDateMax == nil)
        // Nobody has voted for films that are not out.
        #expect(dataSource.lastMovieSort == .popularity(descending: true))
    }

    @Test("now playing leaves out the title itself, which shares everything with itself")
    func nowPlayingMovies() async throws {
        dataSource.discoverMoviesResult = [
            NLSFixture.movie(id: 438_631, genreIDs: [878, 12], year: 2026),
            NLSFixture.movie(id: 1, genreIDs: [878], year: 2026)
        ]

        let result = try await executor.execute(plan(.nowPlaying))

        #expect(result.movies.map(\.id) == [1])
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.releaseDateMin == executor.day(fromToday: -45))
        #expect(filter.releaseDateMax == executor.day(fromToday: 0))
    }

    @Test("genres alone are used when only the title itself shares a keyword with itself")
    func nowPlayingTitleOnly() async throws {
        let itself = NLSFixture.movie(id: 438_631, genreIDs: [878, 12], year: 2026)
        let other = NLSFixture.movie(id: 1, genreIDs: [878], year: 2026)
        dataSource.discoverMoviesHandler = { $0.keywords == nil ? [itself, other] : [itself] }

        let result = try await executor.execute(plan(.nowPlaying))

        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations == [.similarityApproximated])
    }

    @Test("a year on an upcoming prompt narrows it further")
    func upcomingWithYear() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, genreIDs: [878], year: 2027)]

        let result = try await executor.execute(plan(.upcoming, date: .exactYear(2027)))

        #expect(result.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .on(2027))
    }

    @Test("when nothing similar is upcoming the recommendations are returned, and that is reported")
    func nothingUpcoming() async throws {
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 7, year: 2020)]

        let result = try await executor.execute(plan(.upcoming))

        #expect(result.movies.map(\.id) == [7])
        #expect(result.degradations == [.relaxedConstraints])
        #expect(dataSource.recommendedMoviesIDs == [438_631])
    }

    @Test("a genre still narrows upcoming titles, and relaxing both is reported once")
    func upcomingWithGenre() async throws {
        var horror = plan(.upcoming)
        horror.genres = ["Horror"]
        dataSource.discoverMoviesResult = [
            NLSFixture.movie(id: 1, genreIDs: [878], year: 2027),
            NLSFixture.movie(id: 2, genreIDs: [878, 27], year: 2027)
        ]
        let narrowed = try await executor.execute(horror)
        #expect(narrowed.movies.map(\.id) == [2])

        dataSource.discoverMoviesResult = []
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 7, genreIDs: [878], year: 2020)]
        let relaxed = try await executor.execute(horror)
        #expect(relaxed.movies.map(\.id) == [7])
        #expect(relaxed.degradations == [.relaxedConstraints])
    }

    // MARK: - TV series by air date

    @Test("upcoming series are those that have not started")
    func upcomingTVSeries() async throws {
        dataSource.discoverTVSeriesResult = [
            NLSFixture.tvSeries(id: 1, genreIDs: [10765], year: 2027),
            NLSFixture.tvSeries(id: 2, genreIDs: [10765], year: 2019)
        ]

        let result = try await executor.execute(plan(.upcoming, mediaType: .tv))

        #expect(result.tvSeries.map(\.id) == [1])
        #expect(result.degradations == [.similarityApproximated])
        #expect(dataSource.lastTVFilter?.firstAirDateMin == executor.day(fromToday: 1))
        #expect(dataSource.lastTVFilter?.airDateMin == nil)
        #expect(dataSource.lastTVSort == .popularity(descending: true))
    }

    @Test("a series on now can have begun in any year")
    func airingTVSeries() async throws {
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 2, genreIDs: [10765], year: 2019)]

        let result = try await executor.execute(plan(.airingToday, mediaType: .tv))

        #expect(result.tvSeries.map(\.id) == [2])
        #expect(dataSource.lastTVFilter?.firstAirDateMin == nil)
        #expect(dataSource.lastTVFilter?.airDateMin == executor.day(fromToday: 0))
        #expect(dataSource.lastTVFilter?.airDateMax == executor.day(fromToday: 0))
    }

    @Test("the title's own kind is returned when the prompt names none")
    func upcomingWithoutKind() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, genreIDs: [878], year: 2027)]

        let result = try await executor.execute(SearchPlan(intent: .similar, title: "Dune", list: .upcoming))

        #expect(result.movies.map(\.id) == [1])
        #expect(result.tvSeries.isEmpty)
    }

    // MARK: - After this year

    private let afterThisYear = SearchPlan(
        intent: .similar, mediaType: .movie, title: "Dune", date: .yearsFromNow(start: 1, end: nil)
    )

    @Test("titles of later years are found by what they share, not recommended")
    func afterThisYearSharesTraits() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 2027)]

        let result = try await executor.execute(afterThisYear)

        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations == [.similarityApproximated])
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .between(start: 2027, end: 9999))
        #expect(dataSource.lastMovieSort == .popularity(descending: true))
        #expect(dataSource.recommendedMoviesPageNumbers.isEmpty)
    }

    @Test("with no title of a later year the recommendations are given, and it says so")
    func afterThisYearFallsBack() async throws {
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 2, year: 2021)]

        let result = try await executor.execute(afterThisYear)

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations == [.relaxedConstraints])
    }

}
