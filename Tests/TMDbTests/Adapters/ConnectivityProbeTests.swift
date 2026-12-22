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

    /// TEMPORARY: evidence for #570, removed before the pull request opens.
    ///
    /// Reports through `Issue.record`, because CI only surfaces failures. A
    /// documentation-only IPv6 address has no route on a runner without IPv6, so
    /// the network path is unsatisfied, the same state as being offline.
    @Suite(.serialized)
    struct ConnectivityProbeTests {

        private static func outcome(
            of operation: @escaping @Sendable () async throws -> Void
        ) async -> String {
            let clock = ContinuousClock()
            let start = clock.now
            let result = await withTaskGroup(of: String.self) { group in
                group.addTask {
                    do {
                        try await operation()
                        return "returned"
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

        @Test("factory client, no route")
        func factoryClient() async throws {
            let url = try #require(URL(string: "https://[2001:db8::1]/"))
            let client = TMDbFactory.defaultHTTPClientAdapter()
            let outcome = await Self.outcome { _ = try await client.perform(request: HTTPRequest(url: url)) }
            Issue.record("PROBE factory: \(outcome)")
        }

        @Test("plain session, no route", arguments: [true, false])
        func plainSession(waits: Bool) async throws {
            let url = try #require(URL(string: "https://[2001:db8::1]/"))
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 30
            configuration.waitsForConnectivity = waits
            let session = URLSession(configuration: configuration)
            let outcome = await Self.outcome { _ = try await session.data(from: url) }
            Issue.record("PROBE waitsForConnectivity=\(waits): \(outcome)")
        }

    }
#endif
