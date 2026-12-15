//
//  TMDbTVEpisodeServiceGuestRatingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.services, .tvEpisode))
struct TMDbTVEpisodeServiceGuestRatingTests {

    var service: TMDbTVEpisodeService!
    var apiClient: MockAPIClient!

    init() {
        self.apiClient = MockAPIClient()
        self.service = TMDbTVEpisodeService(apiClient: apiClient)
    }

    @Test("addRating with guest session performs request with guest session ID")
    func addRatingWithGuestSessionPerformsRequest() async throws {
        let guestSession = GuestSession.mock()
        apiClient.addResponse(.success(SuccessResult(success: true)))
        let expectedRequest = TVEpisodeAddRatingRequest(
            rating: 7.5,
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: guestSession.guestSessionID
        )

        try await service.addRating(
            7.5,
            toEpisode: 3,
            inSeason: 2,
            inTVSeries: 1399,
            guestSession: guestSession
        )

        #expect(apiClient.lastRequest as? TVEpisodeAddRatingRequest == expectedRequest)
    }

    @Test(
        "addRating with guest session and invalid rating throws invalidRating and performs no request",
        arguments: [0.0, 10.5, 8.3]
    )
    func addRatingWithGuestSessionAndInvalidRatingThrows(rating: Double) async throws {
        await #expect(throws: TMDbError.invalidRating) {
            try await service.addRating(
                rating,
                toEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: GuestSession.mock()
            )
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test(
        "addRating with empty guest session ID throws bad request and performs no request",
        arguments: ["", "  \n "]
    )
    func addRatingWithEmptyGuestSessionIDThrows(guestSessionID: String) async throws {
        let guestSession = GuestSession.mock(guestSessionID: guestSessionID)

        await #expect(throws: Self.emptyGuestSessionIDError) {
            try await service.addRating(
                7.5,
                toEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: guestSession
            )
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test("addRating with guest session when errors throws error")
    func addRatingWithGuestSessionWhenErrorsThrowsError() async throws {
        apiClient.addResponse(.failure(.unknown))

        await #expect(throws: TMDbError.unknown) {
            try await service.addRating(
                7.5,
                toEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: GuestSession.mock()
            )
        }
    }

    @Test("deleteRating with guest session performs request with guest session ID")
    func deleteRatingWithGuestSessionPerformsRequest() async throws {
        let guestSession = GuestSession.mock()
        apiClient.addResponse(.success(SuccessResult(success: true)))
        let expectedRequest = TVEpisodeDeleteRatingRequest(
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: guestSession.guestSessionID
        )

        try await service.deleteRating(
            forEpisode: 3,
            inSeason: 2,
            inTVSeries: 1399,
            guestSession: guestSession
        )

        #expect(apiClient.lastRequest as? TVEpisodeDeleteRatingRequest == expectedRequest)
    }

    @Test(
        "deleteRating with empty guest session ID throws bad request and performs no request",
        arguments: ["", "  \n "]
    )
    func deleteRatingWithEmptyGuestSessionIDThrows(guestSessionID: String) async throws {
        let guestSession = GuestSession.mock(guestSessionID: guestSessionID)

        await #expect(throws: Self.emptyGuestSessionIDError) {
            try await service.deleteRating(
                forEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: guestSession
            )
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test("deleteRating with guest session when errors throws error")
    func deleteRatingWithGuestSessionWhenErrorsThrowsError() async throws {
        apiClient.addResponse(.failure(.unknown))

        await #expect(throws: TMDbError.unknown) {
            try await service.deleteRating(
                forEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: GuestSession.mock()
            )
        }
    }

}

extension TMDbTVEpisodeServiceGuestRatingTests {

    private static let emptyGuestSessionIDError = TMDbError.badRequest(
        TMDbErrorContext(statusMessage: "Guest session ID must not be empty")
    )

}
