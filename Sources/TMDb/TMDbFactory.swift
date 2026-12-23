//
//  TMDbFactory.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

final class TMDbFactory {

    private init() {}

}

extension TMDbFactory {

    static func apiClient(credential: APICredential, httpClient: some HTTPClient) -> some APIClient {
        ErrorMappingAPIClient(
            apiClient: TMDbAPIClient(
                credential: credential,
                baseURL: tmdbAPIBaseURL,
                serialiser: serialiser(),
                httpClient: httpClient
            )
        )
    }

    static func authAPIClient(credential: APICredential, httpClient: some HTTPClient) -> some APIClient {
        ErrorMappingAPIClient(
            apiClient: TMDbAPIClient(
                credential: credential,
                baseURL: .tmdbAPIBase,
                serialiser: authSerialiser(),
                httpClient: httpClient
            )
        )
    }

    static func v4APIClient(credential: APICredential, httpClient: some HTTPClient) -> some APIClient {
        ErrorMappingAPIClient(
            apiClient: TMDbAPIClient(
                credential: credential,
                baseURL: tmdbAPIv4BaseURL,
                serialiser: v4Serialiser(),
                httpClient: httpClient
            )
        )
    }

    static func authenticateURLBuilder() -> some AuthenticateURLBuilding {
        AuthenticateURLBuilder(baseURL: tmdbWebSiteURL)
    }

    static func v4AuthenticateURLBuilder() -> some V4AuthenticateURLBuilding {
        V4AuthenticateURLBuilder(baseURL: tmdbWebSiteURL)
    }

    static func makeServiceDependencies(
        credential: APICredential,
        httpClient: some HTTPClient,
        configuration: TMDbConfiguration
    ) -> TMDbServiceDependencies {
        let wrappedHTTPClient = TMDbFactory.httpClient(
            wrapping: httpClient,
            retryConfiguration: configuration.retry,
            cacheConfiguration: configuration.cache
        )

        return TMDbServiceDependencies(
            apiClient: apiClient(credential: credential, httpClient: wrappedHTTPClient),
            authAPIClient: authAPIClient(credential: credential, httpClient: wrappedHTTPClient),
            v4APIClient: v4APIClient(credential: credential, httpClient: wrappedHTTPClient),
            authenticateURLBuilder: authenticateURLBuilder(),
            v4AuthenticateURLBuilder: v4AuthenticateURLBuilder()
        )
    }

}

extension TMDbFactory {

    static func httpClient(
        wrapping client: some HTTPClient,
        retryConfiguration: RetryConfiguration?,
        cacheConfiguration: CacheConfiguration?
    ) -> any HTTPClient {
        // Order matters: retry wraps the base client, cache wraps retry.
        // Cache hits return immediately; misses go through retry then network.
        var wrapped: any HTTPClient = client

        if let retryConfiguration {
            wrapped = RetryHTTPClient(httpClient: wrapped, configuration: retryConfiguration)
        }

        if let cacheConfiguration {
            wrapped = CacheHTTPClient(httpClient: wrapped, configuration: cacheConfiguration)
        }

        return wrapped
    }

    static func defaultHTTPClientAdapter() -> some HTTPClient {
        URLSessionHTTPClientAdapter(urlSession: urlSession)
    }

    private static let urlSession = URLSession(configuration: urlSessionConfiguration())

    static func urlSessionConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .useProtocolCachePolicy
        configuration.timeoutIntervalForRequest = 30

        #if canImport(FoundationNetworking)
            // swift-corelibs-foundation looks a request up in the cache on a
            // background queue. Cancelling before that lookup replies can crash
            // the process, in `URLSession`'s own task registry. Nothing is lost
            // by going without: it never stores a response with a `Vary`
            // header, which TMDb's responses have. See `knowledge/gotchas.md`.
            configuration.urlCache = nil
        #else
            // Fail an offline request straight away with a network error. Waiting
            // would suspend the caller until connectivity returns, up to the
            // seven-day resource timeout: `timeoutIntervalForRequest` does not
            // start counting until there is a connection.
            configuration.waitsForConnectivity = false
            configuration.urlCache = urlCache()
        #endif

        return configuration
    }

    #if !canImport(FoundationNetworking)
        private static func urlCache() -> URLCache {
            URLCache(memoryCapacity: 50_000_000, diskCapacity: 1_000_000_000)
        }
    #endif

    private static func serialiser() -> some Serialiser {
        TMDbJSONSerialiser()
    }

    private static func authSerialiser() -> some Serialiser {
        TMDbAuthJSONSerialiser()
    }

    private static func v4Serialiser() -> some Serialiser {
        TMDbV4JSONSerialiser()
    }

}

extension TMDbFactory {

    private static var tmdbAPIBaseURL: URL {
        URL.tmdbAPIBase
    }

    private static var tmdbAPIv4BaseURL: URL {
        URL.tmdbAPIv4Base
    }

    private static var tmdbWebSiteURL: URL {
        URL.tmdbWebSite
    }

}
