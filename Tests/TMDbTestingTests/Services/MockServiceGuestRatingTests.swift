//
//  MockServiceGuestRatingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
import TMDb
import TMDbTesting

@Suite(.tags(.testingSupport, .mocks))
struct MockServiceGuestRatingTests {

    let guestSession = GuestSession.sample

    // MARK: - MockMovieService

    @Test("MockMovieService addRating with guest session by default succeeds and records the call")
    func movieAddRatingWithGuestSessionRecordsCall() async throws {
        let service = MockMovieService()

        try await service.addRating(7.5, toMovie: 550, guestSession: guestSession)

        #expect(service.addRatingWithGuestSessionCalls.count == 1)
        let call = try #require(service.addRatingWithGuestSessionCalls.first)
        #expect(call.rating == 7.5)
        #expect(call.movieID == 550)
        #expect(call.guestSession == guestSession)
        #expect(service.addRatingCalls.isEmpty)
    }

    @Test("MockMovieService addRating with guest session throws the injected failure")
    func movieAddRatingWithGuestSessionThrowsInjectedFailure() async {
        let service = MockMovieService()
        service.addRatingWithGuestSessionResult = .failure(.unknown)

        await #expect(throws: TMDbError.unknown) {
            try await service.addRating(7.5, toMovie: 550, guestSession: guestSession)
        }
    }

    @Test("MockMovieService deleteRating with guest session by default succeeds and records the call")
    func movieDeleteRatingWithGuestSessionRecordsCall() async throws {
        let service = MockMovieService()

        try await service.deleteRating(forMovie: 550, guestSession: guestSession)

        #expect(service.deleteRatingWithGuestSessionCalls.count == 1)
        let call = try #require(service.deleteRatingWithGuestSessionCalls.first)
        #expect(call.movieID == 550)
        #expect(call.guestSession == guestSession)
        #expect(service.deleteRatingCalls.isEmpty)
    }

    @Test("MockMovieService deleteRating with guest session throws the injected failure")
    func movieDeleteRatingWithGuestSessionThrowsInjectedFailure() async {
        let service = MockMovieService()
        service.deleteRatingWithGuestSessionResult = .failure(.unknown)

        await #expect(throws: TMDbError.unknown) {
            try await service.deleteRating(forMovie: 550, guestSession: guestSession)
        }
    }

    // MARK: - MockTVSeriesService

    @Test("MockTVSeriesService addRating with guest session by default succeeds and records the call")
    func tvSeriesAddRatingWithGuestSessionRecordsCall() async throws {
        let service = MockTVSeriesService()

        try await service.addRating(7.5, toTVSeries: 1399, guestSession: guestSession)

        #expect(service.addRatingWithGuestSessionCalls.count == 1)
        let call = try #require(service.addRatingWithGuestSessionCalls.first)
        #expect(call.rating == 7.5)
        #expect(call.tvSeriesID == 1399)
        #expect(call.guestSession == guestSession)
        #expect(service.addRatingCalls.isEmpty)
    }

    @Test("MockTVSeriesService addRating with guest session throws the injected failure")
    func tvSeriesAddRatingWithGuestSessionThrowsInjectedFailure() async {
        let service = MockTVSeriesService()
        service.addRatingWithGuestSessionResult = .failure(.unknown)

        await #expect(throws: TMDbError.unknown) {
            try await service.addRating(7.5, toTVSeries: 1399, guestSession: guestSession)
        }
    }

    @Test("MockTVSeriesService deleteRating with guest session by default succeeds and records the call")
    func tvSeriesDeleteRatingWithGuestSessionRecordsCall() async throws {
        let service = MockTVSeriesService()

        try await service.deleteRating(forTVSeries: 1399, guestSession: guestSession)

        #expect(service.deleteRatingWithGuestSessionCalls.count == 1)
        let call = try #require(service.deleteRatingWithGuestSessionCalls.first)
        #expect(call.tvSeriesID == 1399)
        #expect(call.guestSession == guestSession)
        #expect(service.deleteRatingCalls.isEmpty)
    }

    @Test("MockTVSeriesService deleteRating with guest session throws the injected failure")
    func tvSeriesDeleteRatingWithGuestSessionThrowsInjectedFailure() async {
        let service = MockTVSeriesService()
        service.deleteRatingWithGuestSessionResult = .failure(.unknown)

        await #expect(throws: TMDbError.unknown) {
            try await service.deleteRating(forTVSeries: 1399, guestSession: guestSession)
        }
    }

    // MARK: - MockTVEpisodeService

    @Test("MockTVEpisodeService addRating with guest session by default succeeds and records the call")
    func tvEpisodeAddRatingWithGuestSessionRecordsCall() async throws {
        let service = MockTVEpisodeService()

        try await service.addRating(
            7.5,
            toEpisode: 3,
            inSeason: 2,
            inTVSeries: 1399,
            guestSession: guestSession
        )

        #expect(service.addRatingWithGuestSessionCalls.count == 1)
        let call = try #require(service.addRatingWithGuestSessionCalls.first)
        #expect(call.rating == 7.5)
        #expect(call.episodeNumber == 3)
        #expect(call.seasonNumber == 2)
        #expect(call.tvSeriesID == 1399)
        #expect(call.guestSession == guestSession)
        #expect(service.addRatingCalls.isEmpty)
    }

    @Test("MockTVEpisodeService addRating with guest session throws the injected failure")
    func tvEpisodeAddRatingWithGuestSessionThrowsInjectedFailure() async {
        let service = MockTVEpisodeService()
        service.addRatingWithGuestSessionResult = .failure(.unknown)

        await #expect(throws: TMDbError.unknown) {
            try await service.addRating(
                7.5,
                toEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: guestSession
            )
        }
    }

    @Test("MockTVEpisodeService deleteRating with guest session by default succeeds and records the call")
    func tvEpisodeDeleteRatingWithGuestSessionRecordsCall() async throws {
        let service = MockTVEpisodeService()

        try await service.deleteRating(
            forEpisode: 3,
            inSeason: 2,
            inTVSeries: 1399,
            guestSession: guestSession
        )

        #expect(service.deleteRatingWithGuestSessionCalls.count == 1)
        let call = try #require(service.deleteRatingWithGuestSessionCalls.first)
        #expect(call.episodeNumber == 3)
        #expect(call.seasonNumber == 2)
        #expect(call.tvSeriesID == 1399)
        #expect(call.guestSession == guestSession)
        #expect(service.deleteRatingCalls.isEmpty)
    }

    @Test("MockTVEpisodeService deleteRating with guest session throws the injected failure")
    func tvEpisodeDeleteRatingWithGuestSessionThrowsInjectedFailure() async {
        let service = MockTVEpisodeService()
        service.deleteRatingWithGuestSessionResult = .failure(.unknown)

        await #expect(throws: TMDbError.unknown) {
            try await service.deleteRating(
                forEpisode: 3,
                inSeason: 2,
                inTVSeries: 1399,
                guestSession: guestSession
            )
        }
    }

}
