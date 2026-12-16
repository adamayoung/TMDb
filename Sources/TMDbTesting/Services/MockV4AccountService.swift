//
//  MockV4AccountService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

// swiftlint:disable file_length

import Foundation
import TMDb

///
/// A mock `V4AccountService` for use in tests.
///
/// Each method records the calls it receives and returns an injectable stubbed
/// result. By default a freshly-constructed mock returns sample data, so it can
/// be used with zero setup; inject a `Result` into the matching `*Result`
/// property to control the outcome of a method — assert on the value you
/// injected, not on the believable defaults.
///
/// The mock is safe to share across concurrent calls: its recorded state is
/// guarded by a lock.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public final class MockV4AccountService: V4AccountService, @unchecked Sendable {

    private let lock = NSLock()
    private var storage = Storage()

    private struct Storage {
        var favouriteMoviesCalls: [ListCall] = []
        var favouriteMoviesResult: Result<MoviePageableList, TMDbError> = .success(.sample)
        var favouriteTVSeriesCalls: [ListCall] = []
        var favouriteTVSeriesResult: Result<TVSeriesPageableList, TMDbError> = .success(.sample)
        var movieWatchlistCalls: [ListCall] = []
        var movieWatchlistResult: Result<MoviePageableList, TMDbError> = .success(.sample)
        var tvSeriesWatchlistCalls: [ListCall] = []
        var tvSeriesWatchlistResult: Result<TVSeriesPageableList, TMDbError> = .success(.sample)
        var ratedMoviesCalls: [ListCall] = []
        var ratedMoviesResult: Result<PageableListResult<V4RatedMovie>, TMDbError> =
            .success(PageableListResult(results: V4RatedMovie.samples))
        var ratedTVSeriesCalls: [ListCall] = []
        var ratedTVSeriesResult: Result<PageableListResult<V4RatedTVSeries>, TMDbError> =
            .success(PageableListResult(results: V4RatedTVSeries.samples))
        var movieRecommendationsCalls: [RecommendationsCall] = []
        var movieRecommendationsResult: Result<MoviePageableList, TMDbError> = .success(.sample)
        var tvSeriesRecommendationsCalls: [RecommendationsCall] = []
        var tvSeriesRecommendationsResult: Result<TVSeriesPageableList, TMDbError> = .success(.sample)
    }

    ///
    /// Creates a mock v4 account service.
    ///
    public init() {}

    private func withLock<R>(_ body: () -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    ///
    /// The arguments of a single call to one of the favourites, watchlist or
    /// ratings methods.
    ///
    public struct ListCall: Sendable {

        /// The account's object identifier.
        public let accountObjectID: String
        /// The requested page.
        public let page: Int?
        /// The requested sort order.
        public let sortedBy: V4AccountSortBy?
        /// The requested language.
        public let language: String?
        /// The access token the method was called with.
        public let accessToken: String

    }

    ///
    /// The arguments of a single call to one of the recommendations methods.
    ///
    public struct RecommendationsCall: Sendable {

        /// The account's object identifier.
        public let accountObjectID: String
        /// The requested page.
        public let page: Int?
        /// The requested language.
        public let language: String?
        /// The access token the method was called with.
        public let accessToken: String

    }

    // MARK: - favouriteMovies

    ///
    /// The recorded calls to ``favouriteMovies(forAccount:page:sortedBy:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var favouriteMoviesCalls: [ListCall] {
        withLock { storage.favouriteMoviesCalls }
    }

    ///
    /// The stubbed result returned by ``favouriteMovies(forAccount:page:sortedBy:language:accessToken:)``.
    ///
    public var favouriteMoviesResult: Result<MoviePageableList, TMDbError> {
        get { withLock { storage.favouriteMoviesResult } }
        set { withLock { storage.favouriteMoviesResult = newValue } }
    }

    ///
    /// Records the call and returns ``favouriteMoviesResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed movies.
    ///
    public func favouriteMovies(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        let result = withLock {
            storage.favouriteMoviesCalls.append(ListCall(
                accountObjectID: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            ))
            return storage.favouriteMoviesResult
        }

        return try result.get()
    }

    // MARK: - favouriteTVSeries

    ///
    /// The recorded calls to ``favouriteTVSeries(forAccount:page:sortedBy:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var favouriteTVSeriesCalls: [ListCall] {
        withLock { storage.favouriteTVSeriesCalls }
    }

    ///
    /// The stubbed result returned by ``favouriteTVSeries(forAccount:page:sortedBy:language:accessToken:)``.
    ///
    public var favouriteTVSeriesResult: Result<TVSeriesPageableList, TMDbError> {
        get { withLock { storage.favouriteTVSeriesResult } }
        set { withLock { storage.favouriteTVSeriesResult = newValue } }
    }

    ///
    /// Records the call and returns ``favouriteTVSeriesResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed TV series.
    ///
    public func favouriteTVSeries(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        let result = withLock {
            storage.favouriteTVSeriesCalls.append(ListCall(
                accountObjectID: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            ))
            return storage.favouriteTVSeriesResult
        }

        return try result.get()
    }

    // MARK: - movieWatchlist

    ///
    /// The recorded calls to ``movieWatchlist(forAccount:page:sortedBy:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var movieWatchlistCalls: [ListCall] {
        withLock { storage.movieWatchlistCalls }
    }

    ///
    /// The stubbed result returned by ``movieWatchlist(forAccount:page:sortedBy:language:accessToken:)``.
    ///
    public var movieWatchlistResult: Result<MoviePageableList, TMDbError> {
        get { withLock { storage.movieWatchlistResult } }
        set { withLock { storage.movieWatchlistResult = newValue } }
    }

    ///
    /// Records the call and returns ``movieWatchlistResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed movies.
    ///
    public func movieWatchlist(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        let result = withLock {
            storage.movieWatchlistCalls.append(ListCall(
                accountObjectID: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            ))
            return storage.movieWatchlistResult
        }

        return try result.get()
    }

    // MARK: - tvSeriesWatchlist

    ///
    /// The recorded calls to ``tvSeriesWatchlist(forAccount:page:sortedBy:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var tvSeriesWatchlistCalls: [ListCall] {
        withLock { storage.tvSeriesWatchlistCalls }
    }

    ///
    /// The stubbed result returned by ``tvSeriesWatchlist(forAccount:page:sortedBy:language:accessToken:)``.
    ///
    public var tvSeriesWatchlistResult: Result<TVSeriesPageableList, TMDbError> {
        get { withLock { storage.tvSeriesWatchlistResult } }
        set { withLock { storage.tvSeriesWatchlistResult = newValue } }
    }

    ///
    /// Records the call and returns ``tvSeriesWatchlistResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed TV series.
    ///
    public func tvSeriesWatchlist(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        let result = withLock {
            storage.tvSeriesWatchlistCalls.append(ListCall(
                accountObjectID: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            ))
            return storage.tvSeriesWatchlistResult
        }

        return try result.get()
    }

    // MARK: - ratedMovies

    ///
    /// The recorded calls to ``ratedMovies(forAccount:page:sortedBy:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var ratedMoviesCalls: [ListCall] {
        withLock { storage.ratedMoviesCalls }
    }

    ///
    /// The stubbed result returned by ``ratedMovies(forAccount:page:sortedBy:language:accessToken:)``.
    ///
    public var ratedMoviesResult: Result<PageableListResult<V4RatedMovie>, TMDbError> {
        get { withLock { storage.ratedMoviesResult } }
        set { withLock { storage.ratedMoviesResult = newValue } }
    }

    ///
    /// Records the call and returns ``ratedMoviesResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed rated movies.
    ///
    public func ratedMovies(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedMovie> {
        let result = withLock {
            storage.ratedMoviesCalls.append(ListCall(
                accountObjectID: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            ))
            return storage.ratedMoviesResult
        }

        return try result.get()
    }

    // MARK: - ratedTVSeries

    ///
    /// The recorded calls to ``ratedTVSeries(forAccount:page:sortedBy:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var ratedTVSeriesCalls: [ListCall] {
        withLock { storage.ratedTVSeriesCalls }
    }

    ///
    /// The stubbed result returned by ``ratedTVSeries(forAccount:page:sortedBy:language:accessToken:)``.
    ///
    public var ratedTVSeriesResult: Result<PageableListResult<V4RatedTVSeries>, TMDbError> {
        get { withLock { storage.ratedTVSeriesResult } }
        set { withLock { storage.ratedTVSeriesResult = newValue } }
    }

    ///
    /// Records the call and returns ``ratedTVSeriesResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed rated TV series.
    ///
    public func ratedTVSeries(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedTVSeries> {
        let result = withLock {
            storage.ratedTVSeriesCalls.append(ListCall(
                accountObjectID: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            ))
            return storage.ratedTVSeriesResult
        }

        return try result.get()
    }

    // MARK: - movieRecommendations

    ///
    /// The recorded calls to ``movieRecommendations(forAccount:page:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var movieRecommendationsCalls: [RecommendationsCall] {
        withLock { storage.movieRecommendationsCalls }
    }

    ///
    /// The stubbed result returned by ``movieRecommendations(forAccount:page:language:accessToken:)``.
    ///
    public var movieRecommendationsResult: Result<MoviePageableList, TMDbError> {
        get { withLock { storage.movieRecommendationsResult } }
        set { withLock { storage.movieRecommendationsResult = newValue } }
    }

    ///
    /// Records the call and returns ``movieRecommendationsResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed movies.
    ///
    public func movieRecommendations(
        forAccount accountObjectID: String,
        page: Int?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        let result = withLock {
            storage.movieRecommendationsCalls.append(RecommendationsCall(
                accountObjectID: accountObjectID,
                page: page,
                language: language,
                accessToken: accessToken
            ))
            return storage.movieRecommendationsResult
        }

        return try result.get()
    }

    // MARK: - tvSeriesRecommendations

    ///
    /// The recorded calls to ``tvSeriesRecommendations(forAccount:page:language:accessToken:)``,
    /// in the order they were made.
    ///
    public var tvSeriesRecommendationsCalls: [RecommendationsCall] {
        withLock { storage.tvSeriesRecommendationsCalls }
    }

    ///
    /// The stubbed result returned by ``tvSeriesRecommendations(forAccount:page:language:accessToken:)``.
    ///
    public var tvSeriesRecommendationsResult: Result<TVSeriesPageableList, TMDbError> {
        get { withLock { storage.tvSeriesRecommendationsResult } }
        set { withLock { storage.tvSeriesRecommendationsResult = newValue } }
    }

    ///
    /// Records the call and returns ``tvSeriesRecommendationsResult``.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - page: The page of results to return.
    ///    - language: ISO 639-1 language code.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error `TMDbError`.
    ///
    /// - Returns: The stubbed TV series.
    ///
    public func tvSeriesRecommendations(
        forAccount accountObjectID: String,
        page: Int?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        let result = withLock {
            storage.tvSeriesRecommendationsCalls.append(RecommendationsCall(
                accountObjectID: accountObjectID,
                page: page,
                language: language,
                accessToken: accessToken
            ))
            return storage.tvSeriesRecommendationsResult
        }

        return try result.get()
    }

}
