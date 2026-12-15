//
//  TMDbTVSeriesServiceGuestRatingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.services, .tvSeries))
struct TMDbTVSeriesServiceGuestRatingTests {

    var service: TMDbTVSeriesService!
    var apiClient: MockAPIClient!

    init() {
        self.apiClient = MockAPIClient()
        self.service = TMDbTVSeriesService(apiClient: apiClient)
    }

    @Test("addRating with guest session performs request with guest session ID")
    func addRatingWithGuestSessionPerformsRequest() async throws {
        let tvSeriesID = 1399
        let guestSession = GuestSession.mock()
        apiClient.addResponse(.success(SuccessResult(success: true)))
        let expectedRequest = TVSeriesAddRatingRequest(
            rating: 7.5,
            tvSeriesID: tvSeriesID,
            guestSessionID: guestSession.guestSessionID
        )

        try await service.addRating(7.5, toTVSeries: tvSeriesID, guestSession: guestSession)

        #expect(apiClient.lastRequest as? TVSeriesAddRatingRequest == expectedRequest)
    }

    @Test(
        "addRating with guest session and invalid rating throws invalidRating and performs no request",
        arguments: [0.0, 10.5, 8.3]
    )
    func addRatingWithGuestSessionAndInvalidRatingThrows(rating: Double) async throws {
        await #expect(throws: TMDbError.invalidRating) {
            try await service.addRating(rating, toTVSeries: 1399, guestSession: GuestSession.mock())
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
            try await service.addRating(7.5, toTVSeries: 1399, guestSession: guestSession)
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test("addRating with guest session when errors throws error")
    func addRatingWithGuestSessionWhenErrorsThrowsError() async throws {
        apiClient.addResponse(.failure(.unknown))

        await #expect(throws: TMDbError.unknown) {
            try await service.addRating(7.5, toTVSeries: 1399, guestSession: GuestSession.mock())
        }
    }

    @Test("deleteRating with guest session performs request with guest session ID")
    func deleteRatingWithGuestSessionPerformsRequest() async throws {
        let tvSeriesID = 1399
        let guestSession = GuestSession.mock()
        apiClient.addResponse(.success(SuccessResult(success: true)))
        let expectedRequest = TVSeriesDeleteRatingRequest(
            tvSeriesID: tvSeriesID,
            guestSessionID: guestSession.guestSessionID
        )

        try await service.deleteRating(forTVSeries: tvSeriesID, guestSession: guestSession)

        #expect(apiClient.lastRequest as? TVSeriesDeleteRatingRequest == expectedRequest)
    }

    @Test(
        "deleteRating with empty guest session ID throws bad request and performs no request",
        arguments: ["", "  \n "]
    )
    func deleteRatingWithEmptyGuestSessionIDThrows(guestSessionID: String) async throws {
        let guestSession = GuestSession.mock(guestSessionID: guestSessionID)

        await #expect(throws: Self.emptyGuestSessionIDError) {
            try await service.deleteRating(forTVSeries: 1399, guestSession: guestSession)
        }

        #expect(apiClient.requests.isEmpty)
    }

    @Test("deleteRating with guest session when errors throws error")
    func deleteRatingWithGuestSessionWhenErrorsThrowsError() async throws {
        apiClient.addResponse(.failure(.unknown))

        await #expect(throws: TMDbError.unknown) {
            try await service.deleteRating(forTVSeries: 1399, guestSession: GuestSession.mock())
        }
    }

}

extension TMDbTVSeriesServiceGuestRatingTests {

    private static let emptyGuestSessionIDError = TMDbError.badRequest(
        TMDbErrorContext(statusMessage: "Guest session ID must not be empty")
    )

}
