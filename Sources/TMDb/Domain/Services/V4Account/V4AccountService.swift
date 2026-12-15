//
//  V4AccountService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for reading a TMDb account's favourites, watchlist,
/// ratings and personalised recommendations through the v4 API.
///
/// Every method takes the account's object identifier — ``V4AccessToken/accountID``
/// — and the user's access token, obtained through ``V4AuthenticationService``.
/// Unlike the v3 ``AccountService``, no v3 session is needed.
///
/// The personalised recommendations have no v3 equivalent: they are TMDb's
/// "recommended for you" feed for the user.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockV4AccountService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol V4AccountService: Sendable {

    ///
    /// Returns the movies an account has marked as favourites.
    ///
    /// [TMDb API - Account: Favorite Movies](https://developer.themoviedb.org/v4/reference/account-favorite-movies)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's favourite movies.
    ///
    func favouriteMovies(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList

    ///
    /// Returns the TV series an account has marked as favourites.
    ///
    /// [TMDb API - Account: Favorite TV](https://developer.themoviedb.org/v4/reference/account-favorite-tv)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's favourite TV series.
    ///
    func favouriteTVSeries(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList

    ///
    /// Returns the movies on an account's watchlist.
    ///
    /// [TMDb API - Account: Movie Watchlist](https://developer.themoviedb.org/v4/reference/account-movie-watchlist)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the movies on the account's watchlist.
    ///
    func movieWatchlist(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList

    ///
    /// Returns the TV series on an account's watchlist.
    ///
    /// [TMDb API - Account: TV Watchlist](https://developer.themoviedb.org/v4/reference/account-tv-watchlist)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the TV series on the account's watchlist.
    ///
    func tvSeriesWatchlist(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList

    ///
    /// Returns the movies an account has rated, with each rating.
    ///
    /// [TMDb API - Account: Rated Movies](https://developer.themoviedb.org/v4/reference/account-rated-movies)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's rated movies.
    ///
    func ratedMovies(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedMovie>

    ///
    /// Returns the TV series an account has rated, with each rating.
    ///
    /// [TMDb API - Account: Rated TV](https://developer.themoviedb.org/v4/reference/account-rated-tv)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's rated TV series.
    ///
    func ratedTVSeries(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedTVSeries>

    ///
    /// Returns movies TMDb recommends for an account, based on its activity.
    ///
    /// [TMDb API - Account: Movie
    /// Recommendations](https://developer.themoviedb.org/v4/reference/account-movie-recommendations)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of recommended movies.
    ///
    func movieRecommendations(
        forAccount accountObjectID: String,
        page: Int?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList

    ///
    /// Returns TV series TMDb recommends for an account, based on its activity.
    ///
    /// [TMDb API - Account: TV
    /// Recommendations](https://developer.themoviedb.org/v4/reference/account-tv-recommendations)
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier, as returned by
    ///      ``V4AccessToken/accountID``.
    ///    - page: The page of results to return.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of recommended TV series.
    ///
    func tvSeriesRecommendations(
        forAccount accountObjectID: String,
        page: Int?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList

}
