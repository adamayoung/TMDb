//
//  TMDbDiscoverService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbDiscoverService: DiscoverService {

    private let apiClient: any APIClient
    private let configuration: TMDbConfiguration

    init(apiClient: some APIClient, configuration: TMDbConfiguration = .default) {
        self.apiClient = apiClient
        self.configuration = configuration
    }

    func movies(
        filter: DiscoverMovieFilter? = nil,
        sortedBy: MovieSort? = nil,
        page: Int? = nil,
        language: String? = nil
    ) async throws(TMDbError) -> MoviePageableList {
        try Self.validate(releaseTypes: filter?.releaseTypes)

        let languageCode = language ?? configuration.defaultLanguage
        let request = DiscoverMoviesRequest(
            filter: filter,
            sortedBy: sortedBy,
            page: page,
            language: languageCode
        )

        return try await apiClient.perform(request)
    }

    func tvSeries(
        filter: DiscoverTVSeriesFilter? = nil,
        sortedBy: TVSeriesSort? = nil,
        page: Int? = nil,
        language: String? = nil
    ) async throws(TMDbError) -> TVSeriesPageableList {
        try Self.validate(statuses: filter?.withStatus)
        try Self.validate(types: filter?.withType)

        let languageCode = language ?? configuration.defaultLanguage
        let request = DiscoverTVSeriesRequest(
            filter: filter,
            sortedBy: sortedBy,
            page: page,
            language: languageCode
        )

        return try await apiClient.perform(request)
    }

}

extension TMDbDiscoverService {

    /// `ReleaseType.unknown` exists so a release type TMDb adds later decodes
    /// instead of failing a whole response. It is meaningless as a filter: its
    /// implicit raw value would send `with_release_type=7`, which TMDb does not
    /// define, so it is caught here rather than sent.
    private static func validate(releaseTypes: [ReleaseType]?) throws(TMDbError) {
        guard releaseTypes?.contains(.unknown) != true else {
            throw .badRequest(
                TMDbErrorContext(statusMessage: "Release type filter must not contain unknown")
            )
        }
    }

    /// `TVSeriesStatus.unknown` exists so a status TMDb adds later decodes instead
    /// of failing a whole response. It has no `with_status` code, so it is caught
    /// here rather than sent.
    private static func validate(statuses: [TVSeriesStatus]?) throws(TMDbError) {
        guard statuses?.contains(.unknown) != true else {
            throw .badRequest(
                TMDbErrorContext(statusMessage: "Status filter must not contain unknown")
            )
        }
    }

    /// `TVSeriesType.unknown` exists so a type TMDb adds later decodes instead of
    /// failing a whole response. It has no `with_type` code, so it is caught
    /// here rather than sent.
    private static func validate(types: [TVSeriesType]?) throws(TMDbError) {
        guard types?.contains(.unknown) != true else {
            throw .badRequest(
                TMDbErrorContext(statusMessage: "Type filter must not contain unknown")
            )
        }
    }

}
