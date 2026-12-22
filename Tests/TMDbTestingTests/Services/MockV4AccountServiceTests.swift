//
//  MockV4AccountServiceTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
import TMDb
import TMDbTesting

@Suite(.tags(.testingSupport, .mocks, .account))
struct MockV4AccountServiceTests {

    var service: MockV4AccountService

    init() {
        self.service = MockV4AccountService()
    }

    // MARK: - Defaults

    @Test("ratedMovies returns the samples, each with a rating, by default")
    func ratedMoviesReturnsSamplesByDefault() async throws {
        let result = try await service.ratedMovies(forAccount: "abc", accessToken: "token")

        #expect(result.results == V4RatedMovie.samples)
        #expect(!result.results.isEmpty)
    }

    @Test("movieRecommendations returns the sample page by default")
    func movieRecommendationsReturnsSampleByDefault() async throws {
        let result = try await service.movieRecommendations(forAccount: "abc", accessToken: "token")

        #expect(result == .sample)
    }

    // MARK: - Recording

    @Test("favouriteMovies records every argument it was called with")
    func favouriteMoviesRecordsArguments() async throws {
        _ = try await service.favouriteMovies(
            forAccount: "abc",
            page: 2,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: "token"
        )

        #expect(service.favouriteMoviesCalls.count == 1)
        let call = try #require(service.favouriteMoviesCalls.first)
        #expect(call.accountObjectID == "abc")
        #expect(call.page == 2)
        #expect(call.sortedBy == .createdAt(descending: true))
        #expect(call.language == "en")
        #expect(call.accessToken == "token")
    }

    @Test("the tvSeriesWatchlist convenience forwards nils to the requirement")
    func tvSeriesWatchlistConvenienceForwardsNils() async throws {
        _ = try await service.tvSeriesWatchlist(forAccount: "abc", accessToken: "token")

        let call = try #require(service.tvSeriesWatchlistCalls.first)
        #expect(call.page == nil)
        #expect(call.sortedBy == nil)
        #expect(call.language == nil)
    }

    @Test("each method records into its own call list")
    func eachMethodRecordsSeparately() async throws {
        _ = try await service.favouriteTVSeries(forAccount: "abc", accessToken: "token")
        _ = try await service.movieWatchlist(forAccount: "abc", accessToken: "token")
        _ = try await service.ratedTVSeries(forAccount: "abc", accessToken: "token")
        _ = try await service.tvSeriesRecommendations(forAccount: "abc", accessToken: "token")

        #expect(service.favouriteTVSeriesCalls.count == 1)
        #expect(service.movieWatchlistCalls.count == 1)
        #expect(service.ratedTVSeriesCalls.count == 1)
        #expect(service.tvSeriesRecommendationsCalls.count == 1)
        #expect(service.favouriteMoviesCalls.isEmpty)
        #expect(service.ratedMoviesCalls.isEmpty)
    }

    @Test("movieRecommendations records its arguments")
    func movieRecommendationsRecordsArguments() async throws {
        _ = try await service.movieRecommendations(
            forAccount: "abc", page: 3, language: "fr", accessToken: "token"
        )

        let call = try #require(service.movieRecommendationsCalls.first)
        #expect(call.accountObjectID == "abc")
        #expect(call.page == 3)
        #expect(call.language == "fr")
        #expect(call.accessToken == "token")
    }

    // MARK: - Injection

    @Test("ratedMovies returns the injected success")
    func ratedMoviesReturnsInjectedSuccess() async throws {
        let expected = PageableListResult(results: [V4RatedMovie.sample])
        service.ratedMoviesResult = .success(expected)

        let result = try await service.ratedMovies(forAccount: "abc", accessToken: "token")

        #expect(result == expected)
    }

    @Test("movieWatchlist throws the injected failure")
    func movieWatchlistThrowsInjectedFailure() async throws {
        service.movieWatchlistResult = .failure(.unauthorised(TMDbErrorContext()))

        await #expect(throws: TMDbError.unauthorised(TMDbErrorContext())) {
            _ = try await service.movieWatchlist(forAccount: "abc", accessToken: "token")
        }
    }

}
