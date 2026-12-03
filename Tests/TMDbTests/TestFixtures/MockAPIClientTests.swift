//
//  MockAPIClientTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite
struct MockAPIClientTests {

    @Test("perform from many concurrent callers records every request and serves every stub")
    func performFromManyConcurrentCallersRecordsEveryRequest() async throws {
        let apiClient = MockAPIClient()
        let callCount = 200
        for _ in 0 ..< callCount {
            apiClient.addResponse(.success(GenreList.mock()))
        }

        let served = await withTaskGroup(of: Bool.self) { group in
            for _ in 0 ..< callCount {
                group.addTask {
                    (try? await apiClient.perform(MovieGenresRequest(language: nil))) != nil
                }
            }

            return await group.reduce(into: 0) { total, didServe in
                total += didServe ? 1 : 0
            }
        }

        #expect(served == callCount)
        #expect(apiClient.requests.count == callCount)
        #expect(apiClient.remainingResponseCount == 0)
    }

    @Test("perform with no stubbed response records an issue and throws instead of trapping")
    func performWithNoStubbedResponseRecordsIssueAndThrows() async {
        let apiClient = MockAPIClient()

        await withKnownIssue {
            await #expect(throws: TMDbError.unknown) {
                _ = try await apiClient.perform(MovieGenresRequest(language: nil))
            }
        }

        #expect(apiClient.requests.count == 1)
    }

    @Test("perform with a stub of the wrong type records an issue and throws instead of trapping")
    func performWithWrongTypeStubRecordsIssueAndThrows() async {
        let apiClient = MockAPIClient()
        apiClient.addResponse(.success("not a genre list"))

        await withKnownIssue {
            await #expect(throws: TMDbError.unknown) {
                _ = try await apiClient.perform(MovieGenresRequest(language: nil))
            }
        }
    }

    @Test("perform with a stubbed failure throws that failure without recording an issue")
    func performWithStubbedFailureThrowsThatFailure() async {
        let apiClient = MockAPIClient()
        apiClient.addResponse(.failure(.unauthorised()))

        await #expect(throws: TMDbError.unauthorised()) {
            _ = try await apiClient.perform(MovieGenresRequest(language: nil))
        }
    }

    @Test("remainingResponseCount counts stubs not yet consumed")
    func remainingResponseCountCountsUnconsumedStubs() async throws {
        let apiClient = MockAPIClient()
        apiClient.addResponse(.success(GenreList.mock()))
        apiClient.addResponse(.success(GenreList.mock()))

        _ = try await apiClient.perform(MovieGenresRequest(language: nil))

        #expect(apiClient.remainingResponseCount == 1)
    }

    @Test("reset clears requests, stubs and the request index")
    func resetClearsState() async throws {
        let apiClient = MockAPIClient()
        apiClient.addResponse(.success(GenreList.mock()))
        _ = try await apiClient.perform(MovieGenresRequest(language: nil))

        apiClient.reset()
        apiClient.addResponse(.success(GenreList.mock()))
        _ = try await apiClient.perform(MovieGenresRequest(language: nil))

        #expect(apiClient.requests.count == 1)
        #expect(apiClient.remainingResponseCount == 0)
    }

}
