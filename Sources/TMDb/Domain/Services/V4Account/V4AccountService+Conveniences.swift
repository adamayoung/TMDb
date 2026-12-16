//
//  V4AccountService+Conveniences.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Shorter forms of the ``V4AccountService`` requirements.
///
/// Every one of these **drops** parameters rather than defaulting them. A
/// defaulted overload would share its requirement's signature — default values
/// are not part of a signature for witness matching — and so would silently
/// become that requirement's default implementation, recursing forever for any
/// conformer that omitted it. `Scripts/check-defaulted-witnesses.py` fails the
/// lint if one is ever added here.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public extension V4AccountService {

    ///
    /// Returns the first page of an account's favourite movies.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's favourite movies.
    ///
    func favouriteMovies(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        try await favouriteMovies(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of an account's favourite TV series.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's favourite TV series.
    ///
    func favouriteTVSeries(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try await favouriteTVSeries(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of the movies on an account's watchlist.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the movies on the account's watchlist.
    ///
    func movieWatchlist(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        try await movieWatchlist(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of the TV series on an account's watchlist.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the TV series on the account's watchlist.
    ///
    func tvSeriesWatchlist(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try await tvSeriesWatchlist(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of an account's rated movies.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's rated movies.
    ///
    func ratedMovies(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedMovie> {
        try await ratedMovies(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of an account's rated TV series.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of the account's rated TV series.
    ///
    func ratedTVSeries(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedTVSeries> {
        try await ratedTVSeries(
            forAccount: accountObjectID,
            page: nil,
            sortedBy: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of movies TMDb recommends for an account.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of recommended movies.
    ///
    func movieRecommendations(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        try await movieRecommendations(
            forAccount: accountObjectID,
            page: nil,
            language: nil,
            accessToken: accessToken
        )
    }

    ///
    /// Returns the first page of TV series TMDb recommends for an account.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of recommended TV series.
    ///
    func tvSeriesRecommendations(
        forAccount accountObjectID: String,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try await tvSeriesRecommendations(
            forAccount: accountObjectID,
            page: nil,
            language: nil,
            accessToken: accessToken
        )
    }

}
