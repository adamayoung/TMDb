//
//  CacheHTTPClientCacheabilityTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.networking))
struct CacheHTTPClientCacheabilityTests {

    private static let movieURL = "https://api.themoviedb.org/3/movie/550?api_key=x"

    private let mockClient = SequencingHTTPMockClient()
    private let cacheClient: CacheHTTPClient

    init() {
        self.cacheClient = CacheHTTPClient(httpClient: mockClient, configuration: .default)
    }

    private func enqueue(_ body: String) {
        mockClient.enqueue(.success(HTTPResponse(statusCode: 200, data: Data(body.utf8))))
    }

    // MARK: - Credential-issuing GETs

    @Test(
        "a GET that issues a credential is never cached",
        arguments: [
            "https://api.themoviedb.org/3/authentication/token/new?api_key=x",
            "https://api.themoviedb.org/3/authentication/guest_session/new?api_key=x"
        ]
    )
    func credentialIssuingGetIsNotCached(urlString: String) async throws {
        enqueue("{\"id\":\"a\"}")
        enqueue("{\"id\":\"b\"}")
        let url = try #require(URL(string: urlString))

        let first = try await cacheClient.perform(request: HTTPRequest(url: url))
        let second = try await cacheClient.perform(request: HTTPRequest(url: url))

        #expect(first.data == Data("{\"id\":\"a\"}".utf8))
        #expect(second.data == Data("{\"id\":\"b\"}".utf8))
        #expect(mockClient.performCount == 2)
    }

    @Test("a GET that issues a credential does not invalidate cached responses")
    func credentialIssuingGetDoesNotInvalidate() async throws {
        enqueue("{\"id\":550}")
        enqueue("{\"request_token\":\"a\"}")
        let movieURL = try #require(URL(string: Self.movieURL))
        let tokenURL = try #require(URL(string: "https://api.themoviedb.org/3/authentication/token/new?api_key=x"))

        _ = try await cacheClient.perform(request: HTTPRequest(url: movieURL))
        _ = try await cacheClient.perform(request: HTTPRequest(url: tokenURL))
        let cached = try await cacheClient.perform(request: HTTPRequest(url: movieURL))

        #expect(cached.data == Data("{\"id\":550}".utf8))
        #expect(mockClient.performCount == 2)
    }

    // MARK: - Bodies that are not JSON

    @Test(
        "a 200 whose body is not JSON is returned but not cached",
        arguments: ["<html>", "  \n<!DOCTYPE html>", "just a moment", "", " \n"]
    )
    func nonJSONSuccessIsNotCached(body: String) async throws {
        enqueue(body)
        enqueue("{\"id\":550}")
        let url = try #require(URL(string: Self.movieURL))

        let first = try await cacheClient.perform(request: HTTPRequest(url: url))
        let second = try await cacheClient.perform(request: HTTPRequest(url: url))
        let third = try await cacheClient.perform(request: HTTPRequest(url: url))

        #expect(first.data == Data(body.utf8))
        #expect(second.data == Data("{\"id\":550}".utf8))
        #expect(third.data == Data("{\"id\":550}".utf8))
        #expect(mockClient.performCount == 2)
    }

    // MARK: - Requests that ignore cached responses

    @Test("a request ignoring cached responses reaches the network and replaces the cached entry")
    func ignoringCachedResponseReplacesEntry() async throws {
        enqueue("{\"id\":1}")
        enqueue("{\"id\":2}")
        let url = try #require(URL(string: Self.movieURL))

        _ = try await cacheClient.perform(request: HTTPRequest(url: url))
        let reloaded = try await cacheClient.perform(
            request: HTTPRequest(url: url, ignoresCachedResponse: true)
        )
        let cached = try await cacheClient.perform(request: HTTPRequest(url: url))

        #expect(reloaded.data == Data("{\"id\":2}".utf8))
        #expect(cached.data == Data("{\"id\":2}".utf8))
        #expect(mockClient.performCount == 2)
    }

    @Test("a failed request ignoring cached responses leaves the cached entry in place")
    func failedReloadKeepsEntry() async throws {
        enqueue("{\"id\":1}")
        mockClient.enqueue(.failure(URLError(.notConnectedToInternet)))
        let url = try #require(URL(string: Self.movieURL))

        _ = try await cacheClient.perform(request: HTTPRequest(url: url))
        await #expect(throws: URLError.self) {
            try await cacheClient.perform(request: HTTPRequest(url: url, ignoresCachedResponse: true))
        }
        let cached = try await cacheClient.perform(request: HTTPRequest(url: url))

        #expect(cached.data == Data("{\"id\":1}".utf8))
        #expect(mockClient.performCount == 2)
    }

}
