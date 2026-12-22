//
//  ConnectivityProbeTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

#if canImport(Darwin)
    import Foundation
    import Testing
    @testable import TMDb

    /// TEMPORARY: evidence for #570 and #573, removed before the pull request
    /// merges. Reports through `Issue.record`, because CI only surfaces failures.
    @Suite(.serialized)
    struct ConnectivityProbeTests {

        private static func outcome(
            of operation: @escaping @Sendable () async throws -> String
        ) async -> String {
            let clock = ContinuousClock()
            let start = clock.now
            let result = await withTaskGroup(of: String.self) { group in
                group.addTask {
                    do {
                        return try await "returned \(operation())"
                    } catch let error as URLError {
                        return "threw URLError \(error.code.rawValue)"
                    } catch {
                        return "threw \(type(of: error))"
                    }
                }
                group.addTask {
                    try? await Task.sleep(for: .seconds(45))
                    return "STILL WAITING"
                }
                let first = await group.next() ?? "none"
                group.cancelAll()
                return first
            }
            return "\(result) after \(clock.now - start)"
        }

        @Test("factory client, no route, after the fix")
        func factoryClient() async throws {
            let url = try #require(URL(string: "https://[2001:db8::1]/"))
            let client = TMDbFactory.defaultHTTPClientAdapter()
            let outcome = await Self.outcome {
                try await "\(client.perform(request: HTTPRequest(url: url)).statusCode)"
            }
            Issue.record("PROBE fixed factory: \(outcome)")
        }

        @Test("a fresh URLCache entry answers an ordinary request but not a refresh")
        func urlCache() async throws {
            let url = try #require(URL(string: "https://tmdb-probe.invalid/3/configuration"))
            let configuration = TMDbFactory.urlSessionConfiguration()
            let response = try #require(
                HTTPURLResponse(
                    url: url,
                    statusCode: 200,
                    httpVersion: "HTTP/1.1",
                    headerFields: ["Cache-Control": "public, max-age=23412", "Content-Type": "application/json"]
                )
            )
            configuration.urlCache?.storeCachedResponse(
                CachedURLResponse(response: response, data: Data("OLD".utf8)),
                for: URLRequest(url: url)
            )
            try await Task.sleep(for: .seconds(1))
            let client = URLSessionHTTPClientAdapter(urlSession: URLSession(configuration: configuration))
            let ordinary = await Self.outcome {
                let data = try await client.perform(request: HTTPRequest(url: url)).data ?? Data()
                return String(bytes: data, encoding: .utf8) ?? "?"
            }
            let refresh = await Self.outcome {
                let request = HTTPRequest(url: url, ignoresCachedResponse: true)
                let data = try await client.perform(request: request).data ?? Data()
                return String(bytes: data, encoding: .utf8) ?? "?"
            }
            Issue.record("PROBE URLCache ordinary: \(ordinary); refresh: \(refresh)")
        }

    }
#endif
