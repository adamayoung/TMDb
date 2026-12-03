//
//  TMDbConfigurationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

struct TMDbConfigurationTests {

    @Test("init with default values creates configuration with nil values")
    func initWithDefaultValues() {
        let configuration = TMDbConfiguration()

        #expect(configuration.defaultLanguage == nil)
        #expect(configuration.defaultCountry == nil)
    }

    @Test("init with language creates configuration with language")
    func initWithLanguage() {
        let configuration = TMDbConfiguration(defaultLanguage: "en-US")

        #expect(configuration.defaultLanguage == "en-US")
        #expect(configuration.defaultCountry == nil)
    }

    @Test("init with country creates configuration with country")
    func initWithCountry() {
        let configuration = TMDbConfiguration(defaultCountry: "US")

        #expect(configuration.defaultLanguage == nil)
        #expect(configuration.defaultCountry == "US")
    }

    @Test("init with language and country creates configuration with both")
    func initWithLanguageAndCountry() {
        let configuration = TMDbConfiguration(defaultLanguage: "es-ES", defaultCountry: "ES")

        #expect(configuration.defaultLanguage == "es-ES")
        #expect(configuration.defaultCountry == "ES")
    }

    @Test("default returns configuration with nil values")
    func defaultConfiguration() {
        let configuration = TMDbConfiguration.default

        #expect(configuration.defaultLanguage == nil)
        #expect(configuration.defaultCountry == nil)
    }

    @Test("system returns the configuration for the current locale")
    func systemUsesCurrentLocale() {
        let configuration = TMDbConfiguration.system

        #expect(configuration == TMDbConfiguration.system(for: .current))
    }

    @Test("system for a locale returns its language and country")
    func systemForLocaleReturnsLanguageAndCountry() {
        let locale = Locale(identifier: "en_GB")

        let configuration = TMDbConfiguration.system(for: locale)

        #expect(configuration.defaultLanguage == locale.language.minimalIdentifier)
        #expect(configuration.defaultLanguage?.hasPrefix("en") == true)
        #expect(configuration.defaultCountry == "GB")
    }

    @Test(
        "system for a locale with an undetermined language returns a nil language",
        arguments: ["und", "", "und_US"]
    )
    func systemForUndeterminedLocaleReturnsNilLanguage(identifier: String) {
        let locale = Locale(identifier: identifier)

        let configuration = TMDbConfiguration.system(for: locale)

        #expect(configuration.defaultLanguage == nil)
        #expect(configuration.defaultCountry == locale.region?.identifier)
    }

    @Test("system returns nil country when locale has no region")
    func systemCountryNilWhenNoRegion() {
        let localeWithoutRegion = Locale(identifier: "en")

        #expect(localeWithoutRegion.region == nil)
        #expect(localeWithoutRegion.region?.identifier == nil)
    }

    @Test("equatable returns true for equal configurations")
    func equatableEqual() {
        let configuration1 = TMDbConfiguration(defaultLanguage: "en", defaultCountry: "US")
        let configuration2 = TMDbConfiguration(defaultLanguage: "en", defaultCountry: "US")

        #expect(configuration1 == configuration2)
    }

    @Test("equatable returns false for different configurations")
    func equatableNotEqual() {
        let configuration1 = TMDbConfiguration(defaultLanguage: "en", defaultCountry: "US")
        let configuration2 = TMDbConfiguration(defaultLanguage: "es", defaultCountry: "ES")

        #expect(configuration1 != configuration2)
    }

    @Test("default has retry nil")
    func defaultRetryIsNil() {
        let configuration = TMDbConfiguration()

        #expect(configuration.retry == nil)
    }

    @Test("init with retry stores retry configuration")
    func initWithRetry() {
        let retryConfig = RetryConfiguration(maxRetries: 5)
        let configuration = TMDbConfiguration(retry: retryConfig)

        #expect(configuration.retry == retryConfig)
    }

    @Test("equatable with retry returns true for equal configurations")
    func equatableWithRetry() {
        let configuration1 = TMDbConfiguration(
            defaultLanguage: "en",
            retry: .default
        )
        let configuration2 = TMDbConfiguration(
            defaultLanguage: "en",
            retry: .default
        )

        #expect(configuration1 == configuration2)
    }

    @Test("equatable with different retry returns false")
    func equatableWithDifferentRetry() {
        let configuration1 = TMDbConfiguration(retry: .default)
        let configuration2 = TMDbConfiguration(retry: RetryConfiguration(maxRetries: 10))

        #expect(configuration1 != configuration2)
    }

    @Test("default has cache nil")
    func defaultCacheIsNil() {
        let configuration = TMDbConfiguration()

        #expect(configuration.cache == nil)
    }

    @Test("init with cache stores cache configuration")
    func initWithCache() {
        let cacheConfig = CacheConfiguration(defaultTTL: .seconds(600), maximumEntryCount: 50)
        let configuration = TMDbConfiguration(cache: cacheConfig)

        #expect(configuration.cache == cacheConfig)
    }

    @Test("equatable with cache returns true for equal configurations")
    func equatableWithCache() {
        let configuration1 = TMDbConfiguration(
            defaultLanguage: "en",
            cache: .default
        )
        let configuration2 = TMDbConfiguration(
            defaultLanguage: "en",
            cache: .default
        )

        #expect(configuration1 == configuration2)
    }

    @Test("equatable with different cache returns false")
    func equatableWithDifferentCache() {
        let configuration1 = TMDbConfiguration(cache: .default)
        let configuration2 = TMDbConfiguration(
            cache: CacheConfiguration(maximumEntryCount: 50)
        )

        #expect(configuration1 != configuration2)
    }

}
