//
//  TMDbConfiguration.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Configuration options for the TMDb client.
///
/// Use this struct to set default language and country values that will be applied
/// to API requests when explicit values are not provided. Optionally enable
/// automatic retry and response caching.
///
/// ```swift
/// let configuration = TMDbConfiguration(
///     defaultLanguage: "es-ES",
///     defaultCountry: "ES"
/// )
/// let client = TMDbClient(apiKey: "your-api-key", configuration: configuration)
/// ```
///
public struct TMDbConfiguration: Sendable, Equatable {

    ///
    /// The default ISO 639-1 language code to use for API requests.
    ///
    /// When set, this value will be used as the default language parameter
    /// for methods that accept a language parameter, unless an explicit
    /// language is provided.
    ///
    /// Example values: `"en"`, `"es"`, `"fr"`, `"de"`.
    ///
    public let defaultLanguage: String?

    ///
    /// The default ISO 3166-1 country code to use for API requests.
    ///
    /// When set, this value will be used as the default country parameter
    /// for methods that accept a country parameter, unless an explicit
    /// country is provided.
    ///
    /// Example values: `"US"`, `"GB"`, `"ES"`, `"DE"`.
    ///
    public let defaultCountry: String?

    ///
    /// The retry configuration for automatic retry with exponential backoff.
    ///
    /// When set, transient HTTP errors such as rate limiting (HTTP 429) and
    /// server errors (HTTP 5xx) will be automatically retried according to
    /// the provided configuration.
    ///
    /// When `nil` (the default), no automatic retry is performed.
    ///
    /// ```swift
    /// let configuration = TMDbConfiguration(
    ///     retry: .default
    /// )
    /// ```
    ///
    public let retry: RetryConfiguration?

    ///
    /// The cache configuration for in-memory HTTP response caching.
    ///
    /// When set, successful GET responses are automatically cached in memory.
    /// User-specific requests (with session IDs) bypass the cache. Any
    /// successful POST, PUT or DELETE request — or a state-changing GET such as
    /// clearing a list — invalidates the entire cache, including reads that were
    /// already in flight.
    ///
    /// When `nil` (the default), no in-memory response caching is performed.
    /// Note that on Apple platforms the default `URLSession` adapter already
    /// caches responses on disk via `URLCache`, independently of this setting;
    /// see <doc:CachingResponses>.
    ///
    /// ```swift
    /// let configuration = TMDbConfiguration(
    ///     cache: .default
    /// )
    /// ```
    ///
    public let cache: CacheConfiguration?

    ///
    /// Creates a TMDb configuration with optional default language,
    /// country, retry, and cache settings.
    ///
    /// - Parameters:
    ///   - defaultLanguage: The default ISO 639-1 language code. Defaults to `nil`.
    ///   - defaultCountry: The default ISO 3166-1 country code. Defaults to `nil`.
    ///   - retry: The retry configuration for automatic retry. Defaults to `nil` (no retry).
    ///   - cache: The cache configuration for response caching. Defaults to `nil` (no caching).
    ///
    public init(
        defaultLanguage: String? = nil,
        defaultCountry: String? = nil,
        retry: RetryConfiguration? = nil,
        cache: CacheConfiguration? = nil
    ) {
        self.defaultLanguage = defaultLanguage
        self.defaultCountry = defaultCountry
        self.retry = retry
        self.cache = cache
    }

    ///
    /// The default configuration with no language or country defaults set.
    ///
    public static let `default` = TMDbConfiguration()

    ///
    /// A configuration using the system's current language and country settings.
    ///
    /// Uses `Locale.current` to detect:
    /// - Language: `Locale.current.language.minimalIdentifier` - returns the minimal BCP-47
    ///   identifier (e.g., "en", "es", "zh-Hans", "zh-Hant"). May include script subtag for
    ///   languages that require disambiguation.
    /// - Country: `Locale.current.region?.identifier` (e.g., "US", "GB"). Returns `nil` if
    ///   the system locale has no region configured.
    ///
    /// A locale with no determinable language — the `und` ("undetermined") identifier, or
    /// an empty one — leaves ``defaultLanguage`` `nil` rather than sending a meaningless
    /// `language` to TMDb.
    ///
    /// > Important: On a server, the process locale usually reflects how the host or
    /// > container was configured rather than who the request is for — and a Linux
    /// > container often has no locale configured at all. Server deployments should pass
    /// > an explicit ``TMDbConfiguration`` (or ``default``) instead of relying on this.
    ///
    public static var system: TMDbConfiguration {
        system(for: .current)
    }

    ///
    /// A configuration using the language and country of the given locale.
    ///
    /// This is ``system`` with the locale injected, so the `und` handling can be tested
    /// against a fixed locale rather than whatever the test host is configured with.
    ///
    /// - Parameter locale: The locale to read the language and country from.
    ///
    /// - Returns: A configuration using the locale's language and country, each `nil` when
    ///   the locale does not determine one.
    ///
    static func system(for locale: Locale) -> TMDbConfiguration {
        TMDbConfiguration(
            defaultLanguage: determinedLanguage(of: locale),
            defaultCountry: locale.region?.identifier
        )
    }

    private static func determinedLanguage(of locale: Locale) -> String? {
        // Checked on the language code, not on `minimalIdentifier`: minimising
        // an undetermined language can fill in a *likely* one, which would be a
        // guess dressed up as the user's choice.
        guard let languageCode = locale.language.languageCode?.identifier,
              !languageCode.isEmpty,
              languageCode != "und"
        else {
            return nil
        }

        let identifier = locale.language.minimalIdentifier
        guard !identifier.isEmpty, identifier != "und", !identifier.hasPrefix("und-") else {
            return nil
        }

        return identifier
    }

}
