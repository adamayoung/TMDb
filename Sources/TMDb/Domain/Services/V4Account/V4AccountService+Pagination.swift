//
//  V4AccountService+Pagination.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

// swiftlint:disable file_length

import Foundation

///
/// Auto-pagination extensions for ``V4AccountService``.
///
/// These methods provide lazy `AsyncSequence`-based iteration over the
/// paginated v4 account endpoints, eliminating the need for manual pagination
/// logic.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public extension V4AccountService {

    // MARK: - Item-Level Iteration

    ///
    /// Returns an async sequence of all of an account's favourite movies, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``MovieListItem`` objects.
    ///
    func allFavouriteMovies(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<MovieListItem> {
        PagedAsyncSequence { [self] page in
            try await favouriteMovies(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all of an account's favourite TV series, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``TVSeriesListItem`` objects.
    ///
    func allFavouriteTVSeries(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<TVSeriesListItem> {
        PagedAsyncSequence { [self] page in
            try await favouriteTVSeries(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all the movies on an account's watchlist, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``MovieListItem`` objects.
    ///
    func allMovieWatchlist(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<MovieListItem> {
        PagedAsyncSequence { [self] page in
            try await movieWatchlist(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all the TV series on an account's watchlist, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``TVSeriesListItem`` objects.
    ///
    func allTVSeriesWatchlist(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<TVSeriesListItem> {
        PagedAsyncSequence { [self] page in
            try await tvSeriesWatchlist(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all of an account's rated movies, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``V4RatedMovie`` objects.
    ///
    func allRatedMovies(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<V4RatedMovie> {
        PagedAsyncSequence { [self] page in
            try await ratedMovies(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all of an account's rated TV series, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``V4RatedTVSeries`` objects.
    ///
    func allRatedTVSeries(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<V4RatedTVSeries> {
        PagedAsyncSequence { [self] page in
            try await ratedTVSeries(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of every movie TMDb recommends for an account, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``MovieListItem`` objects.
    ///
    func allMovieRecommendations(
        forAccount accountObjectID: String,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<MovieListItem> {
        PagedAsyncSequence { [self] page in
            try await movieRecommendations(
                forAccount: accountObjectID,
                page: page,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of every TV series TMDb recommends for an account, across all pages.
    ///
    /// Pages are fetched lazily as items are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields individual ``TVSeriesListItem`` objects.
    ///
    func allTVSeriesRecommendations(
        forAccount accountObjectID: String,
        language: String? = nil,
        accessToken: String
    ) -> PagedAsyncSequence<TVSeriesListItem> {
        PagedAsyncSequence { [self] page in
            try await tvSeriesRecommendations(
                forAccount: accountObjectID,
                page: page,
                language: language,
                accessToken: accessToken
            )
        }
    }

    // MARK: - Page-Level Iteration

    ///
    /// Returns an async sequence of all of an account's favourite movies, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``MovieListItem`` objects.
    ///
    func allFavouriteMoviesPages(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<MovieListItem> {
        PagedPagesAsyncSequence { [self] page in
            try await favouriteMovies(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all of an account's favourite TV series, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``TVSeriesListItem`` objects.
    ///
    func allFavouriteTVSeriesPages(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<TVSeriesListItem> {
        PagedPagesAsyncSequence { [self] page in
            try await favouriteTVSeries(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all the movies on an account's watchlist, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``MovieListItem`` objects.
    ///
    func allMovieWatchlistPages(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<MovieListItem> {
        PagedPagesAsyncSequence { [self] page in
            try await movieWatchlist(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all the TV series on an account's watchlist, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``TVSeriesListItem`` objects.
    ///
    func allTVSeriesWatchlistPages(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<TVSeriesListItem> {
        PagedPagesAsyncSequence { [self] page in
            try await tvSeriesWatchlist(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all of an account's rated movies, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``V4RatedMovie`` objects.
    ///
    func allRatedMoviesPages(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<V4RatedMovie> {
        PagedPagesAsyncSequence { [self] page in
            try await ratedMovies(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of all of an account's rated TV series, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - sortedBy: How to order the results.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``V4RatedTVSeries`` objects.
    ///
    func allRatedTVSeriesPages(
        forAccount accountObjectID: String,
        sortedBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<V4RatedTVSeries> {
        PagedPagesAsyncSequence { [self] page in
            try await ratedTVSeries(
                forAccount: accountObjectID,
                page: page,
                sortedBy: sortedBy,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of every movie TMDb recommends for an account, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``MovieListItem`` objects.
    ///
    func allMovieRecommendationsPages(
        forAccount accountObjectID: String,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<MovieListItem> {
        PagedPagesAsyncSequence { [self] page in
            try await movieRecommendations(
                forAccount: accountObjectID,
                page: page,
                language: language,
                accessToken: accessToken
            )
        }
    }

    ///
    /// Returns an async sequence of every TV series TMDb recommends for an account, a page at a time.
    ///
    /// Pages are fetched lazily as they are consumed from the sequence.
    ///
    /// - Parameters:
    ///    - accountObjectID: The account's object identifier.
    ///    - language: ISO 639-1 language code to display results in.
    ///    - accessToken: The account owner's access token.
    ///
    /// - Returns: An async sequence that yields ``PageableListResult`` pages of
    ///   ``TVSeriesListItem`` objects.
    ///
    func allTVSeriesRecommendationsPages(
        forAccount accountObjectID: String,
        language: String? = nil,
        accessToken: String
    ) -> PagedPagesAsyncSequence<TVSeriesListItem> {
        PagedPagesAsyncSequence { [self] page in
            try await tvSeriesRecommendations(
                forAccount: accountObjectID,
                page: page,
                language: language,
                accessToken: accessToken
            )
        }
    }

}
