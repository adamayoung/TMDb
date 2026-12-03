//
//  TMDbFindService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbFindService: FindService {

    private let apiClient: any APIClient
    private let configuration: TMDbConfiguration

    init(apiClient: some APIClient, configuration: TMDbConfiguration = .default) {
        self.apiClient = apiClient
        self.configuration = configuration
    }

    func find(
        externalID: String,
        externalSource: ExternalSource,
        language: String?
    ) async throws(TMDbError) -> FindResults {
        try Self.validate(externalID: externalID)
        let languageCode = language ?? configuration.defaultLanguage
        let request = FindByIDRequest(
            externalID: externalID,
            externalSource: externalSource,
            language: languageCode
        )

        return try await apiClient.perform(request)
    }

}

extension TMDbFindService {

    private static func validate(externalID: String) throws(TMDbError) {
        try externalID.validateNotEmpty(message: "External ID must not be empty")
    }

}
