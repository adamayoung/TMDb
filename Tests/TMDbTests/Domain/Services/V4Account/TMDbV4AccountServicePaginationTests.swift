//
//  TMDbV4AccountServicePaginationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// Every `all…` and `all…Pages` sequence on ``V4AccountService``: each must
/// walk to the last page, reading the right path and passing its arguments
/// through to the requirement.
///
@Suite(.tags(.services, .account))
struct TMDbV4AccountServicePaginationTests {

    var service: TMDbV4AccountService!
    var apiClient: MockAPIClient!

    let accountObjectID = "abc"
    let token = "user-token"

    init() {
        self.apiClient = MockAPIClient()
        self.service = TMDbV4AccountService(apiClient: apiClient)
    }

    private func page<Item>(_ number: Int, of items: [Item]) -> PageableListResult<Item> {
        PageableListResult(page: number, results: items, totalResults: items.count * 2, totalPages: 2)
    }

    private func ratedMovies() -> [V4RatedMovie] {
        [V4RatedMovie(movie: .mock(), rating: V4AccountRating(value: 8))]
    }

    private func ratedTVSeries() -> [V4RatedTVSeries] {
        [V4RatedTVSeries(tvSeries: .mock(), rating: V4AccountRating(value: 8))]
    }

    private func assertLastRequest(path: String, sorted: Bool) throws {
        let request = try #require(apiClient.lastRequest)
        #expect(request.path == "/account/abc/\(path)")
        #expect(request.queryItems["page"] == "2")
        #expect(request.queryItems["language"] == "en")
        #expect(request.queryItems["sort_by"] == (sorted ? "created_at.desc" : nil))
        #expect(request.headers["Authorization"] == "Bearer user-token")
    }

}

// MARK: - Item-level sequences

extension TMDbV4AccountServicePaginationTests {

    @Test("allFavouriteMovies yields every item across both pages")
    func allFavouriteMovies() async throws {
        let items = [MovieListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allFavouriteMovies(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "movie/favorites", sorted: true)
    }

    @Test("allFavouriteTVSeries yields every item across both pages")
    func allFavouriteTVSeries() async throws {
        let items = [TVSeriesListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allFavouriteTVSeries(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "tv/favorites", sorted: true)
    }

    @Test("allMovieWatchlist yields every item across both pages")
    func allMovieWatchlist() async throws {
        let items = [MovieListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allMovieWatchlist(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "movie/watchlist", sorted: true)
    }

    @Test("allTVSeriesWatchlist yields every item across both pages")
    func allTVSeriesWatchlist() async throws {
        let items = [TVSeriesListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allTVSeriesWatchlist(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "tv/watchlist", sorted: true)
    }

    @Test("allRatedMovies yields every item across both pages")
    func allRatedMovies() async throws {
        let items = ratedMovies()
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allRatedMovies(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "movie/rated", sorted: true)
    }

    @Test("allRatedTVSeries yields every item across both pages")
    func allRatedTVSeries() async throws {
        let items = ratedTVSeries()
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allRatedTVSeries(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "tv/rated", sorted: true)
    }

    @Test("allMovieRecommendations yields every item across both pages")
    func allMovieRecommendations() async throws {
        let items = [MovieListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allMovieRecommendations(
            forAccount: accountObjectID,
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "movie/recommendations", sorted: false)
    }

    @Test("allTVSeriesRecommendations yields every item across both pages")
    func allTVSeriesRecommendations() async throws {
        let items = [TVSeriesListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var count = 0
        for try await _ in service.allTVSeriesRecommendations(
            forAccount: accountObjectID,
            language: "en",
            accessToken: token
        ) {
            count += 1
        }

        #expect(count == items.count * 2)
        try assertLastRequest(path: "tv/recommendations", sorted: false)
    }

}

// MARK: - Page-level sequences

extension TMDbV4AccountServicePaginationTests {

    @Test("allFavouriteMoviesPages yields both pages")
    func allFavouriteMoviesPages() async throws {
        let items = [MovieListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [MoviePageableList] = []
        for try await page in service.allFavouriteMoviesPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "movie/favorites", sorted: true)
    }

    @Test("allFavouriteTVSeriesPages yields both pages")
    func allFavouriteTVSeriesPages() async throws {
        let items = [TVSeriesListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [TVSeriesPageableList] = []
        for try await page in service.allFavouriteTVSeriesPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "tv/favorites", sorted: true)
    }

    @Test("allMovieWatchlistPages yields both pages")
    func allMovieWatchlistPages() async throws {
        let items = [MovieListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [MoviePageableList] = []
        for try await page in service.allMovieWatchlistPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "movie/watchlist", sorted: true)
    }

    @Test("allTVSeriesWatchlistPages yields both pages")
    func allTVSeriesWatchlistPages() async throws {
        let items = [TVSeriesListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [TVSeriesPageableList] = []
        for try await page in service.allTVSeriesWatchlistPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "tv/watchlist", sorted: true)
    }

    @Test("allRatedMoviesPages yields both pages")
    func allRatedMoviesPages() async throws {
        let items = ratedMovies()
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [PageableListResult<V4RatedMovie>] = []
        for try await page in service.allRatedMoviesPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "movie/rated", sorted: true)
    }

    @Test("allRatedTVSeriesPages yields both pages")
    func allRatedTVSeriesPages() async throws {
        let items = ratedTVSeries()
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [PageableListResult<V4RatedTVSeries>] = []
        for try await page in service.allRatedTVSeriesPages(
            forAccount: accountObjectID,
            sortedBy: .createdAt(descending: true),
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "tv/rated", sorted: true)
    }

    @Test("allMovieRecommendationsPages yields both pages")
    func allMovieRecommendationsPages() async throws {
        let items = [MovieListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [MoviePageableList] = []
        for try await page in service.allMovieRecommendationsPages(
            forAccount: accountObjectID,
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "movie/recommendations", sorted: false)
    }

    @Test("allTVSeriesRecommendationsPages yields both pages")
    func allTVSeriesRecommendationsPages() async throws {
        let items = [TVSeriesListItem].mocks
        apiClient.addResponse(.success(page(1, of: items)))
        apiClient.addResponse(.success(page(2, of: items)))

        var pages: [TVSeriesPageableList] = []
        for try await page in service.allTVSeriesRecommendationsPages(
            forAccount: accountObjectID,
            language: "en",
            accessToken: token
        ) {
            pages.append(page)
        }

        #expect(pages.map(\.page) == [1, 2])
        try assertLastRequest(path: "tv/recommendations", sorted: false)
    }

}
