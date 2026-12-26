//
//  DiscoverIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(
    .integrationGate,
    .serialized,
    .tags(.discover),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct DiscoverIntegrationTests {

    var discoverService: (any DiscoverService)!

    init() {
        self.discoverService = CredentialHelper.shared.makeClient().discover
    }

    @Test("movies")
    func movies() async throws {
        let movieList = try await discoverService.movies()

        #expect(!movieList.results.isEmpty)
    }

    @Test("movies with filter")
    func moviesWithFilter() async throws {
        let filter = DiscoverMovieFilter(
            genres: [28],
            voteAverageMin: 7.0
        )

        let movieList = try await discoverService.movies(filter: filter)

        #expect(!movieList.results.isEmpty)
    }

    @Test("movies with country returns that country's release dates")
    func moviesWithCountryReturnsThatCountrysReleaseDates() async throws {
        // Amélie opened in France in April 2001 and in the United States
        // that November.
        let amelieID = 194
        let frenchFilter = DiscoverMovieFilter(
            originalLanguage: "fr", primaryReleaseYear: .on(2001), country: "FR"
        )
        let americanFilter = DiscoverMovieFilter(
            originalLanguage: "fr", primaryReleaseYear: .on(2001), country: "US"
        )

        let frenchList = try await discoverService.movies(filter: frenchFilter, sortedBy: .voteCount())
        let americanList = try await discoverService.movies(filter: americanFilter, sortedBy: .voteCount())

        let frenchDate = try #require(frenchList.results.first { $0.id == amelieID }?.releaseDate)
        let americanDate = try #require(americanList.results.first { $0.id == amelieID }?.releaseDate)
        #expect(frenchDate < americanDate)
    }

    @Test("movies with keywords replaces the deprecated keyword movies endpoint")
    func moviesWithKeywords() async throws {
        let keywordID = 378
        let filter = DiscoverMovieFilter(keywords: [keywordID])

        let movieList = try await discoverService.movies(filter: filter)

        #expect(movieList.results.isEmpty == false)
        #expect(movieList.totalResults >= 1)
    }

    @Test("movies with genres joined by OR")
    func moviesWithGenresJoinedByOr() async throws {
        let filter = DiscoverMovieFilter()
            .withGenres([28, 12], joinedBy: .or)

        let movieList = try await discoverService.movies(filter: filter)

        #expect(!movieList.results.isEmpty)
    }

    @Test("movies with genres joined by AND")
    func moviesWithGenresJoinedByAnd() async throws {
        let filter = DiscoverMovieFilter()
            .withGenres([28, 12], joinedBy: .and)

        let movieList = try await discoverService.movies(filter: filter)

        #expect(!movieList.results.isEmpty)
    }

    @Test("movies AND join is at least as restrictive as OR join")
    func moviesAndJoinIsAtLeastAsRestrictiveAsOrJoin() async throws {
        let orFilter = DiscoverMovieFilter()
            .withGenres([28, 12], joinedBy: .or)
        let andFilter = DiscoverMovieFilter()
            .withGenres([28, 12], joinedBy: .and)

        let orList = try await discoverService.movies(filter: orFilter)
        let andList = try await discoverService.movies(filter: andFilter)

        let orTotal = orList.totalResults
        let andTotal = andList.totalResults

        // Matching ANY of the genres can never yield fewer results than
        // matching ALL of them.
        #expect(orTotal >= andTotal)
    }

    @Test("movies with companies joined by OR match more than either company alone")
    func moviesWithCompaniesJoinedByOr() async throws {
        let either = try await discoverService.movies(
            filter: DiscoverMovieFilter().withCompanies([420, 3], joinedBy: .or)
        )
        let first = try await discoverService.movies(filter: DiscoverMovieFilter().withCompanies([420]))
        let second = try await discoverService.movies(filter: DiscoverMovieFilter().withCompanies([3]))

        let eitherTotal = either.totalResults
        #expect(eitherTotal > first.totalResults)
        #expect(eitherTotal > second.totalResults)
    }

    /// The `Date`-granular bounds are accepted and applied by TMDb.
    ///
    /// Deliberately **not** asserting that every returned `releaseDate` falls
    /// inside the window: `release_date.gte`/`.lte` bound *any* release type,
    /// while the `release_date` on a list row is the **primary** release, so a
    /// film with a 2024 festival run and a 2023 primary release legitimately
    /// matches. See `knowledge/tmdb-api-notes.md`, "discover/movie has two
    /// distinct release-date filters".
    ///
    /// The one-day GMT boundary is proved deterministically in
    /// `DayPrecisionDateTests.discoverMoviesRequestSendsGMTCalendarDay`, which
    /// asserts the emitted query item directly. A live result set cannot
    /// distinguish a one-day shift.
    @Test("movies with release date range")
    func moviesWithReleaseDateRange() async throws {
        let rangeStart = Date(timeIntervalSince1970: 1_704_067_200) // 2024-01-01T00:00:00Z
        let rangeEnd = Date(timeIntervalSince1970: 1_735_603_200) // 2024-12-31T00:00:00Z
        let filter = DiscoverMovieFilter(releaseDateMin: rangeStart, releaseDateMax: rangeEnd)

        let movieList = try await discoverService.movies(filter: filter)

        #expect(!movieList.results.isEmpty)

        // The window is applied, not ignored: some result must sit inside it.
        // A wholly-ignored filter would return the unfiltered popular list,
        // which spans decades.
        let releaseDates = movieList.results.compactMap(\.releaseDate)
        #expect(releaseDates.contains { $0 >= rangeStart && $0 <= rangeEnd })
    }

    @Test("movies without watch providers")
    func moviesWithoutWatchProviders() async throws {
        let filter = DiscoverMovieFilter(withoutWatchProviders: [8])

        let movieList = try await discoverService.movies(filter: filter)

        #expect(!movieList.results.isEmpty)
    }

    @Test("movies with release types")
    func moviesWithReleaseTypes() async throws {
        let filter = DiscoverMovieFilter(releaseTypes: [.limited, .theatrical])

        let movieList = try await discoverService.movies(filter: filter)

        #expect(!movieList.results.isEmpty)
    }

    @Test("TV series")
    func tvSeries() async throws {
        let tvSeriesList = try await discoverService.tvSeries()

        #expect(!tvSeriesList.results.isEmpty)
    }

    @Test("TV series with filter")
    func tvSeriesWithFilter() async throws {
        let filter = DiscoverTVSeriesFilter(firstAirDateYear: 2024)

        let tvSeriesList = try await discoverService.tvSeries(
            filter: filter
        )

        #expect(!tvSeriesList.results.isEmpty)
    }

    /// `with_status` takes the numeric codes `0`–`5` while `/tv/{id}` spells
    /// the same statuses out as strings; one ended series is fetched back to
    /// check the two encodings line up.
    @Test("TV series with status")
    func tvSeriesWithStatus() async throws {
        let filter = DiscoverTVSeriesFilter(withStatus: [.ended])

        let tvSeriesList = try await discoverService.tvSeries(filter: filter)

        let first = try #require(tvSeriesList.results.first)
        let tvSeries = try await CredentialHelper.shared.makeClient().tvSeries
            .details(forTVSeries: first.id)
        #expect(tvSeries.status == .ended)
    }

    /// `with_type` takes the numeric codes `0`–`6` while `/tv/{id}` spells the
    /// same types out as strings; one talk show is fetched back to check the
    /// two encodings line up, including the two-word `"Talk Show"`.
    @Test("TV series with type")
    func tvSeriesWithType() async throws {
        let filter = DiscoverTVSeriesFilter(withType: [.talkShow])

        let tvSeriesList = try await discoverService.tvSeries(filter: filter)

        let first = try #require(tvSeriesList.results.first)
        let tvSeries = try await CredentialHelper.shared.makeClient().tvSeries
            .details(forTVSeries: first.id)
        #expect(tvSeries.type == .talkShow)
    }

    @Test("TV series including null first air dates")
    func tvSeriesIncludingNullFirstAirDates() async throws {
        let filter = DiscoverTVSeriesFilter(includeNullFirstAirDates: true)

        let tvSeriesList = try await discoverService.tvSeries(filter: filter)

        #expect(!tvSeriesList.results.isEmpty)
    }

    @Test("TV series without watch providers")
    func tvSeriesWithoutWatchProviders() async throws {
        let filter = DiscoverTVSeriesFilter(withoutWatchProviders: [8])

        let tvSeriesList = try await discoverService.tvSeries(filter: filter)

        #expect(!tvSeriesList.results.isEmpty)
    }

    @Test("TV series with genres joined by OR")
    func tvSeriesWithGenresJoinedByOr() async throws {
        let filter = DiscoverTVSeriesFilter()
            .withGenres([18, 10765], joinedBy: .or)

        let tvSeriesList = try await discoverService.tvSeries(filter: filter)

        #expect(!tvSeriesList.results.isEmpty)
    }

    @Test("TV series with genres joined by AND")
    func tvSeriesWithGenresJoinedByAnd() async throws {
        let filter = DiscoverTVSeriesFilter()
            .withGenres([18, 10765], joinedBy: .and)

        let tvSeriesList = try await discoverService.tvSeries(filter: filter)

        #expect(!tvSeriesList.results.isEmpty)
    }

    @Test("TV series with companies joined by OR match more than either company alone")
    func tvSeriesWithCompaniesJoinedByOr() async throws {
        let either = try await discoverService.tvSeries(
            filter: DiscoverTVSeriesFilter().withCompanies([420, 3268], joinedBy: .or)
        )
        let first = try await discoverService.tvSeries(filter: DiscoverTVSeriesFilter().withCompanies([420]))
        let second = try await discoverService.tvSeries(filter: DiscoverTVSeriesFilter().withCompanies([3268]))

        let eitherTotal = either.totalResults
        #expect(eitherTotal > first.totalResults)
        #expect(eitherTotal > second.totalResults)
    }

    @Test("TV series AND join is at least as restrictive as OR join")
    func tvSeriesAndJoinIsAtLeastAsRestrictiveAsOrJoin() async throws {
        let orFilter = DiscoverTVSeriesFilter()
            .withGenres([18, 10765], joinedBy: .or)
        let andFilter = DiscoverTVSeriesFilter()
            .withGenres([18, 10765], joinedBy: .and)

        let orList = try await discoverService.tvSeries(filter: orFilter)
        let andList = try await discoverService.tvSeries(filter: andFilter)

        let orTotal = orList.totalResults
        let andTotal = andList.totalResults

        // Matching ANY of the genres can never yield fewer results than
        // matching ALL of them.
        #expect(orTotal >= andTotal)
    }

}
