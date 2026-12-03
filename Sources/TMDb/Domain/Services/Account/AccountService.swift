//
//  AccountService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining account data from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockAccountService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol AccountService: Sendable {

    ///
    /// Returns the TMDb user's account details.
    ///
    /// - Parameter session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The user's account details.
    ///
    func details(session: Session) async throws(TMDbError) -> AccountDetails

    ///
    /// Returns a list of the user's favourited movies.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of the user's favourited movies.
    ///
    func favouriteMovies(
        sortedBy: FavouriteSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> MoviePageableList

    ///
    /// Returns a list of the user's favourited TV series.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of the user's favourited TV series.
    ///
    func favouriteTVSeries(
        sortedBy: FavouriteSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> TVSeriesPageableList

    ///
    /// Adds a movie to a user's favourites.
    ///
    /// - Parameters:
    ///   - movieID: The movie identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func addFavourite(
        movie movieID: Movie.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Removes a movie from a user's favourites.
    ///
    /// - Parameters:
    ///   - movieID: The movie identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func removeFavourite(
        movie movieID: Movie.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Adds a TV series to a user's favourites.
    ///
    /// - Parameters:
    ///   - tvSeriesID: The TV series identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func addFavourite(
        tvSeries tvSeriesID: TVSeries.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Removes a TV series from a user's favourites.
    ///
    /// - Parameters:
    ///   - tvSeriesID: The TV series identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func removeFavourite(
        tvSeries tvSeriesID: TVSeries.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Returns a list of movies in the user's watchlist.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of movies in the user's watchlist.
    ///
    func movieWatchlist(
        sortedBy: WatchlistSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> MoviePageableList

    ///
    /// Returns a list of TV series in the user's watchlist.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of TV series in the user's watchlist.
    ///
    func tvSeriesWatchlist(
        sortedBy: WatchlistSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> TVSeriesPageableList

    ///
    /// Adds a movie to a user's watchlist.
    ///
    /// - Parameters:
    ///   - movieID: The movie identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func addToWatchlist(
        movie movieID: Movie.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Removes a movie from a user's watchlist.
    ///
    /// - Parameters:
    ///   - movieID: The movie identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func removeFromWatchlist(
        movie movieID: Movie.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Adds a TV series to a user's watchlist.
    ///
    /// - Parameters:
    ///   - tvSeriesID: The TV series identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func addToWatchlist(
        tvSeries tvSeriesID: TVSeries.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Removes a TV series from a user's watchlist.
    ///
    /// - Parameters:
    ///   - tvSeriesID: The TV series identifier.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func removeFromWatchlist(
        tvSeries tvSeriesID: TVSeries.ID,
        accountID: Int,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Returns a list of movies rated by the user.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of movies rated by the user.
    ///
    func ratedMovies(
        sortedBy: RatedSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> MoviePageableList

    ///
    /// Returns a list of TV series rated by the user.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of TV series rated by the user.
    ///
    func ratedTVSeries(
        sortedBy: RatedSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> TVSeriesPageableList

    ///
    /// Returns a list of TV episodes rated by the user.
    ///
    /// - Parameters:
    ///   - sortedBy: How results should be sorted.
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of TV episodes rated by the user.
    ///
    func ratedTVEpisodes(
        sortedBy: RatedSort?,
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> TVEpisodePageableList

    ///
    /// Returns a list of the user's custom lists.
    ///
    /// - Parameters:
    ///   - page: The page of results to return.
    ///   - accountID: The user's account identifier.
    ///   - session: The user's TMDb session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A list of the user's custom lists.
    ///
    func lists(
        page: Int?,
        accountID: Int,
        session: Session
    ) async throws(TMDbError) -> MediaListSummaryPageableList

}
