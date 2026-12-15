//
//  TMDbV4AccountService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbV4AccountService: V4AccountService {

    private let apiClient: any APIClient

    init(apiClient: some APIClient) {
        self.apiClient = apiClient
    }

    func favouriteMovies(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        try await perform(
            accountObjectID: accountObjectID,
            media: .movie,
            collection: .favourites,
            page: page,
            sortBy: sortedBy,
            language: language,
            accessToken: accessToken
        )
    }

    func favouriteTVSeries(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try await perform(
            accountObjectID: accountObjectID,
            media: .tvSeries,
            collection: .favourites,
            page: page,
            sortBy: sortedBy,
            language: language,
            accessToken: accessToken
        )
    }

    func movieWatchlist(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        try await perform(
            accountObjectID: accountObjectID,
            media: .movie,
            collection: .watchlist,
            page: page,
            sortBy: sortedBy,
            language: language,
            accessToken: accessToken
        )
    }

    func tvSeriesWatchlist(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try await perform(
            accountObjectID: accountObjectID,
            media: .tvSeries,
            collection: .watchlist,
            page: page,
            sortBy: sortedBy,
            language: language,
            accessToken: accessToken
        )
    }

    func ratedMovies(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedMovie> {
        try await perform(
            accountObjectID: accountObjectID,
            media: .movie,
            collection: .rated,
            page: page,
            sortBy: sortedBy,
            language: language,
            accessToken: accessToken
        )
    }

    func ratedTVSeries(
        forAccount accountObjectID: String,
        page: Int?,
        sortedBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> PageableListResult<V4RatedTVSeries> {
        try await perform(
            accountObjectID: accountObjectID,
            media: .tvSeries,
            collection: .rated,
            page: page,
            sortBy: sortedBy,
            language: language,
            accessToken: accessToken
        )
    }

    func movieRecommendations(
        forAccount accountObjectID: String,
        page: Int?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> MoviePageableList {
        try await perform(
            accountObjectID: accountObjectID,
            media: .movie,
            collection: .recommendations,
            page: page,
            sortBy: nil,
            language: language,
            accessToken: accessToken
        )
    }

    func tvSeriesRecommendations(
        forAccount accountObjectID: String,
        page: Int?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try await perform(
            accountObjectID: accountObjectID,
            media: .tvSeries,
            collection: .recommendations,
            page: page,
            sortBy: nil,
            language: language,
            accessToken: accessToken
        )
    }

}

extension TMDbV4AccountService {

    // swiftlint:disable:next function_parameter_count
    private func perform<Response: Decodable & Sendable>(
        accountObjectID: String,
        media: V4AccountMedia,
        collection: V4AccountCollection,
        page: Int?,
        sortBy: V4AccountSortBy?,
        language: String?,
        accessToken: String
    ) async throws(TMDbError) -> Response {
        try accountObjectID.validateNotEmpty(message: "Account object ID must not be empty")
        try accessToken.validateNotEmpty(message: "Access token must not be empty")
        let request = V4AccountMediaRequest<Response>(
            accountObjectID: accountObjectID,
            media: media,
            collection: collection,
            page: page,
            sortBy: sortBy,
            language: language,
            accessToken: accessToken
        )

        return try await apiClient.perform(request)
    }

}
