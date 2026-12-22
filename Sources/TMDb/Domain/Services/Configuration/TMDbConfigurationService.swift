//
//  TMDbConfigurationService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbConfigurationService: ConfigurationService {

    private let apiClient: any APIClient

    init(apiClient: some APIClient) {
        self.apiClient = apiClient
    }

    func apiConfiguration() async throws(TMDbError) -> APIConfiguration {
        try await apiConfiguration(ignoringCachedResponse: false)
    }

    func countries(language: String?) async throws(TMDbError) -> [Country] {
        let request = CountriesConfigurationRequest(language: language)

        return try await apiClient.perform(request)
    }

    func jobsByDepartment() async throws(TMDbError) -> [Department] {
        let request = JobsConfigurationRequest()

        return try await apiClient.perform(request)
    }

    func languages() async throws(TMDbError) -> [Language] {
        let request = LanguaguesConfigurationRequest()

        return try await apiClient.perform(request)
    }

    func primaryTranslations() async throws(TMDbError) -> [String] {
        let request = ConfigurationPrimaryTranslationsRequest()

        return try await apiClient.perform(request)
    }

    func timezones() async throws(TMDbError) -> [Timezone] {
        let request = ConfigurationTimezonesRequest()

        return try await apiClient.perform(request)
    }

}

extension TMDbConfigurationService: APIConfigurationProvider {

    func apiConfiguration(
        ignoringCachedResponse: Bool
    ) async throws(TMDbError) -> APIConfiguration {
        let request = APIConfigurationRequest(ignoresCachedResponse: ignoringCachedResponse)

        return try await apiClient.perform(request)
    }

}
