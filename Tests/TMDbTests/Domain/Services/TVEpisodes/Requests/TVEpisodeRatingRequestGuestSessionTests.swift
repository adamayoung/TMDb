//
//  TVEpisodeRatingRequestGuestSessionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.requests, .tvEpisode))
struct TVEpisodeRatingRequestGuestSessionTests {

    @Test("TVEpisodeAddRatingRequest with guest session ID has the episode rating path")
    func addRatingPath() {
        let request = TVEpisodeAddRatingRequest(
            rating: 7.5,
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: "guest123"
        )

        #expect(request.path == "/tv/1399/season/2/episode/3/rating")
    }

    @Test("TVEpisodeAddRatingRequest with guest session ID sets only guest_session_id")
    func addRatingQueryItemsContainsOnlyGuestSessionID() {
        let request = TVEpisodeAddRatingRequest(
            rating: 7.5,
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: "guest123"
        )

        #expect(request.queryItems.count == 1)
        #expect(request.queryItems["guest_session_id"] == "guest123")
        #expect(request.queryItems["session_id"] == nil)
    }

    @Test("TVEpisodeAddRatingRequest with guest session ID is a POST with the rating body")
    func addRatingMethodAndBody() {
        let request = TVEpisodeAddRatingRequest(
            rating: 7.5,
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: "guest123"
        )

        #expect(request.method == .post)
        #expect(request.body == RatingBody(value: 7.5))
    }

    @Test("TVEpisodeDeleteRatingRequest with guest session ID has the episode rating path")
    func deleteRatingPath() {
        let request = TVEpisodeDeleteRatingRequest(
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: "guest123"
        )

        #expect(request.path == "/tv/1399/season/2/episode/3/rating")
    }

    @Test("TVEpisodeDeleteRatingRequest with guest session ID sets only guest_session_id")
    func deleteRatingQueryItemsContainsOnlyGuestSessionID() {
        let request = TVEpisodeDeleteRatingRequest(
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: "guest123"
        )

        #expect(request.queryItems.count == 1)
        #expect(request.queryItems["guest_session_id"] == "guest123")
        #expect(request.queryItems["session_id"] == nil)
    }

    @Test("TVEpisodeDeleteRatingRequest with guest session ID is a DELETE with no body")
    func deleteRatingMethodAndBody() {
        let request = TVEpisodeDeleteRatingRequest(
            episodeNumber: 3,
            seasonNumber: 2,
            tvSeriesID: 1399,
            guestSessionID: "guest123"
        )

        #expect(request.method == .delete)
        #expect(request.body == nil)
    }

}
