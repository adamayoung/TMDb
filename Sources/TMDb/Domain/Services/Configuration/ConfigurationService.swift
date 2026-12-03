//
//  ConfigurationService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining configuration data from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockConfigurationService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol ConfigurationService: Sendable {

    ///
    /// Returns the TMDb API system wide configuration information.
    ///
    /// [TMDb API - Configuration: Details](https://developer.themoviedb.org/reference/configuration-details)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The API configuration.
    ///
    func apiConfiguration() async throws(TMDbError) -> APIConfiguration

    ///
    /// Returns the list of countries used throughout TMDb.
    ///
    /// [TMDb API - Configuration: Countries](https://developer.themoviedb.org/reference/configuration-countries)
    ///
    /// - Parameter language: ISO 639-1 language code to display results in. Defaults to the client's configured default
    /// language.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Countries used throughout TMDb.
    ///
    func countries(language: String?) async throws(TMDbError) -> [Country]

    ///
    /// Returns a list of the jobs and departments used on TMDb.
    ///
    /// [TMDb API - Configuration: Jobs](https://developer.themoviedb.org/reference/configuration-jobs)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Jobs and departments used on TMDb.
    ///
    func jobsByDepartment() async throws(TMDbError) -> [Department]

    ///
    /// Returns the list of languages (ISO 639-1 tags) used throughout TMDb.
    ///
    /// [TMDb API - Configuration: Languages](https://developer.themoviedb.org/reference/configuration-languages)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Languages used throughout TMDb.
    ///
    func languages() async throws(TMDbError) -> [Language]

    ///
    /// Returns a list of the officially supported translations on TMDb.
    ///
    /// [TMDb API - Configuration: Primary
    /// Translations](https://developer.themoviedb.org/reference/configuration-primary-translations)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Primary translations used throughout TMDb.
    ///
    func primaryTranslations() async throws(TMDbError) -> [String]

    ///
    /// Returns the list of timezones used throughout TMDb.
    ///
    /// [TMDb API - Configuration: Timezones](https://developer.themoviedb.org/reference/configuration-timezones)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Timezones used throughout TMDb.
    ///
    func timezones() async throws(TMDbError) -> [Timezone]

}

public extension ConfigurationService {

    ///
    /// Returns the list of countries used throughout TMDb.
    ///
    /// [TMDb API - Configuration: Countries](https://developer.themoviedb.org/reference/configuration-countries)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Countries used throughout TMDb.
    ///
    /// - Note: This convenience omits `language` rather than defaulting it, so
    /// that its signature stays distinct from the requirement it forwards to. A
    /// defaulted overload would instead become that requirement's default
    /// implementation.
    ///
    func countries() async throws(TMDbError) -> [Country] {
        try await countries(language: nil)
    }

}
