//
//  TMDbV4AccountServiceTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.services, .account))
struct TMDbV4AccountServiceTests {

    var service: TMDbV4AccountService!
    var apiClient: MockAPIClient!

    let accountObjectID = "1a2b3c4d5e6f7a8b9c0d1e2f"
    let token = "user-token"

    init() {
        self.apiClient = MockAPIClient()
        self.service = TMDbV4AccountService(apiClient: apiClient)
    }

    private func ratedMovies() -> PageableListResult<V4RatedMovie> {
        PageableListResult(
            page: 1,
            results: [V4RatedMovie(movie: .mock(), rating: V4AccountRating(value: 8))],
            totalResults: 1,
            totalPages: 1
        )
    }

    private func ratedTVSeries() -> PageableListResult<V4RatedTVSeries> {
        PageableListResult(
            page: 1,
            results: [V4RatedTVSeries(tvSeries: .mock(), rating: V4AccountRating(value: 9))],
            totalResults: 1,
            totalPages: 1
        )
    }

    // MARK: - favourites

    @Test("favouriteMovies returns the page and builds the full request")
    func favouriteMoviesBuildsFullRequest() async throws {
        let expected = MoviePageableList.mock()
        apiClient.addResponse(.success(expected))

        let result = try await service.favouriteMovies(
            forAccount: accountObjectID,
            page: 2,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        )

        #expect(result == expected)
        let request = try #require(apiClient.lastRequest as? V4AccountMediaRequest<MoviePageableList>)
        #expect(request.path == "/account/\(accountObjectID)/movie/favorites")
        #expect(request.queryItems["page"] == "2")
        #expect(request.queryItems["sort_by"] == "created_at.desc")
        #expect(request.queryItems["language"] == "en")
        #expect(request.headers["Authorization"] == "Bearer user-token")
    }

    @Test("favouriteTVSeries reads the TV favourites path")
    func favouriteTVSeriesPath() async throws {
        let expected = TVSeriesPageableList.mock()
        apiClient.addResponse(.success(expected))

        let result = try await service.favouriteTVSeries(forAccount: accountObjectID, accessToken: token)

        #expect(result == expected)
        let request = try #require(apiClient.lastRequest as? V4AccountMediaRequest<TVSeriesPageableList>)
        #expect(request.path == "/account/\(accountObjectID)/tv/favorites")
        #expect(request.queryItems.isEmpty)
    }

    // MARK: - watchlist

    @Test("movieWatchlist reads the movie watchlist path")
    func movieWatchlistPath() async throws {
        let expected = MoviePageableList.mock()
        apiClient.addResponse(.success(expected))

        let result = try await service.movieWatchlist(forAccount: accountObjectID, accessToken: token)

        #expect(result == expected)
        let request = try #require(apiClient.lastRequest as? V4AccountMediaRequest<MoviePageableList>)
        #expect(request.path == "/account/\(accountObjectID)/movie/watchlist")
    }

    @Test("tvSeriesWatchlist reads the TV watchlist path, with its sort order")
    func tvSeriesWatchlistPath() async throws {
        let expected = TVSeriesPageableList.mock()
        apiClient.addResponse(.success(expected))

        let result = try await service.tvSeriesWatchlist(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: .createdAt(),
            language: nil,
            accessToken: token
        )

        #expect(result == expected)
        let request = try #require(apiClient.lastRequest as? V4AccountMediaRequest<TVSeriesPageableList>)
        #expect(request.path == "/account/\(accountObjectID)/tv/watchlist")
        #expect(request.queryItems["sort_by"] == "created_at.asc")
    }

    // MARK: - rated

    @Test("ratedMovies reads the rated movies path")
    func ratedMoviesPath() async throws {
        let expected = ratedMovies()
        apiClient.addResponse(.success(expected))

        let result = try await service.ratedMovies(forAccount: accountObjectID, accessToken: token)

        #expect(result == expected)
        let request = try #require(
            apiClient.lastRequest as? V4AccountMediaRequest<PageableListResult<V4RatedMovie>>
        )
        #expect(request.path == "/account/\(accountObjectID)/movie/rated")
    }

    @Test("ratedTVSeries reads the rated TV path")
    func ratedTVSeriesPath() async throws {
        let expected = ratedTVSeries()
        apiClient.addResponse(.success(expected))

        let result = try await service.ratedTVSeries(forAccount: accountObjectID, accessToken: token)

        #expect(result == expected)
        let request = try #require(
            apiClient.lastRequest as? V4AccountMediaRequest<PageableListResult<V4RatedTVSeries>>
        )
        #expect(request.path == "/account/\(accountObjectID)/tv/rated")
    }

    // MARK: - recommendations

    @Test("movieRecommendations builds the full request, with no sort order")
    func movieRecommendationsBuildsFullRequest() async throws {
        let expected = MoviePageableList.mock()
        apiClient.addResponse(.success(expected))

        let result = try await service.movieRecommendations(
            forAccount: accountObjectID,
            page: 3,
            language: "fr",
            accessToken: token
        )

        #expect(result == expected)
        let request = try #require(apiClient.lastRequest as? V4AccountMediaRequest<MoviePageableList>)
        #expect(request.path == "/account/\(accountObjectID)/movie/recommendations")
        #expect(request.queryItems["page"] == "3")
        #expect(request.queryItems["language"] == "fr")
        #expect(request.queryItems["sort_by"] == nil)
        #expect(request.headers["Authorization"] == "Bearer user-token")
    }

    @Test("tvSeriesRecommendations reads the TV recommendations path")
    func tvSeriesRecommendationsPath() async throws {
        let expected = TVSeriesPageableList.mock()
        apiClient.addResponse(.success(expected))

        let result = try await service.tvSeriesRecommendations(forAccount: accountObjectID, accessToken: token)

        #expect(result == expected)
        let request = try #require(apiClient.lastRequest as? V4AccountMediaRequest<TVSeriesPageableList>)
        #expect(request.path == "/account/\(accountObjectID)/tv/recommendations")
    }

    // MARK: - path encoding

    @Test("the account object id is percent-encoded as a path segment")
    func accountObjectIDIsPathEncoded() async throws {
        apiClient.addResponse(.success(MoviePageableList.mock()))

        _ = try await service.movieWatchlist(forAccount: "a/b?c", accessToken: token)

        let request = try #require(apiClient.lastRequest)
        #expect(request.path == "/account/a%2Fb%3Fc/movie/watchlist")
    }

    // MARK: - validation

    @Test("an empty account object id throws bad request without a call")
    func emptyAccountObjectIDThrows() async throws {
        await #expect(throws: TMDbError.badRequest(
            TMDbErrorContext(statusMessage: "Account object ID must not be empty")
        )) {
            _ = try await service.ratedMovies(forAccount: " ", accessToken: token)
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test("an empty access token throws bad request without a call")
    func emptyAccessTokenThrows() async throws {
        await #expect(throws: TMDbError.badRequest(
            TMDbErrorContext(statusMessage: "Access token must not be empty")
        )) {
            _ = try await service.movieRecommendations(forAccount: accountObjectID, accessToken: "")
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test("an API error is passed through")
    func apiErrorPassesThrough() async throws {
        apiClient.addResponse(.failure(.unauthorised(TMDbErrorContext(statusMessage: "nope"))))

        await #expect(throws: TMDbError.unauthorised(TMDbErrorContext(statusMessage: "nope"))) {
            _ = try await service.favouriteMovies(forAccount: accountObjectID, accessToken: token)
        }
    }

    // MARK: - pagination

    @Test("allMovieRecommendations yields items from every page")
    func allMovieRecommendationsYieldsEveryPage() async throws {
        let page1 = MoviePageableList.mock(page: 1, totalPages: 2)
        let page2 = MoviePageableList.mock(page: 2, totalPages: 2)
        apiClient.addResponse(.success(page1))
        apiClient.addResponse(.success(page2))

        var items: [MovieListItem] = []
        for try await item in service.allMovieRecommendations(forAccount: accountObjectID, accessToken: token) {
            items.append(item)
        }

        #expect(items.count == page1.results.count + page2.results.count)
        #expect(apiClient.requests.count == 2)
        let request = try #require(apiClient.lastRequest)
        #expect(request.queryItems["page"] == "2")
    }

    @Test("allRatedTVSeriesPages yields page objects and threads the sort order")
    func allRatedTVSeriesPagesYieldsPages() async throws {
        apiClient.addResponse(.success(ratedTVSeries()))

        var pages: [PageableListResult<V4RatedTVSeries>] = []
        for try await page in service.allRatedTVSeriesPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.count == 1)
        let request = try #require(apiClient.lastRequest)
        #expect(request.queryItems["sort_by"] == "created_at.desc")
    }

}
