//
//  TMDbClientCachingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

/// Drives the whole client with caching enabled, because the bugs these cover
/// only appear once a service is composed with the cache beneath it.
@Suite(.tags(.networking))
struct TMDbClientCachingTests {

    private let mockClient = SequencingHTTPMockClient()
    private let client: TMDbClient

    init() {
        self.client = TMDbClient(
            apiKey: "abc123",
            httpClient: mockClient,
            configuration: TMDbConfiguration(cache: .default)
        )
    }

    private func enqueue(_ body: String) {
        mockClient.enqueue(.success(HTTPResponse(statusCode: 200, data: Data(body.utf8))))
    }

    private static func configurationBody(posterSize: String) -> String {
        """
        {
            "images": {
                "base_url": "http://image.tmdb.org/t/p/",
                "secure_base_url": "https://image.tmdb.org/t/p/",
                "backdrop_sizes": [],
                "logo_sizes": [],
                "poster_sizes": ["\(posterSize)"],
                "profile_sizes": [],
                "still_sizes": []
            },
            "change_keys": []
        }
        """
    }

    @Test("two sign-ins are given different request tokens")
    func signInsAreGivenDifferentRequestTokens() async throws {
        for token in ["token-a", "token-b"] {
            enqueue(
                """
                {"success": true, "expires_at": "2026-12-22 02:00:00 UTC", "request_token": "\(token)"}
                """
            )
        }

        let first = try await client.authentication.requestToken()
        let second = try await client.authentication.requestToken()

        #expect(first.requestToken == "token-a")
        #expect(second.requestToken == "token-b")
    }

    @Test("images.refresh returns the new configuration rather than the cached response")
    func imagesRefreshReturnsNewConfiguration() async throws {
        enqueue(Self.configurationBody(posterSize: "w92"))
        enqueue(Self.configurationBody(posterSize: "w500"))

        let initial = try await client.images.imagesConfiguration()
        let refreshed = try await client.images.refresh()
        let afterRefresh = try await client.images.imagesConfiguration()
        let direct = try await client.configurations.apiConfiguration()

        #expect(initial.posterSizes == ["w92"])
        #expect(refreshed.posterSizes == ["w500"])
        #expect(afterRefresh.posterSizes == ["w500"])
        #expect(direct.images.posterSizes == ["w500"])
        #expect(mockClient.performCount == 2)
        #expect(mockClient.allRequests.map(\.ignoresCachedResponse) == [false, true])
    }

    @Test("the first images configuration fetch may still be answered from the cache")
    func firstImagesConfigurationFetchUsesCache() async throws {
        enqueue(Self.configurationBody(posterSize: "w92"))

        _ = try await client.configurations.apiConfiguration()
        let images = try await client.images.imagesConfiguration()

        #expect(images.posterSizes == ["w92"])
        #expect(mockClient.performCount == 1)
    }

}
