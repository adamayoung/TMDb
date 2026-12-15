//
//  TVSeriesRatingRequestGuestSessionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.requests, .tvSeries))
struct TVSeriesRatingRequestGuestSessionTests {

    @Test("TVSeriesAddRatingRequest with guest session ID has the TV series rating path")
    func addRatingPath() {
        let request = TVSeriesAddRatingRequest(rating: 7.5, tvSeriesID: 1399, guestSessionID: "guest123")

        #expect(request.path == "/tv/1399/rating")
    }

    @Test("TVSeriesAddRatingRequest with guest session ID sets only guest_session_id")
    func addRatingQueryItemsContainsOnlyGuestSessionID() {
        let request = TVSeriesAddRatingRequest(rating: 7.5, tvSeriesID: 1399, guestSessionID: "guest123")

        #expect(request.queryItems.count == 1)
        #expect(request.queryItems["guest_session_id"] == "guest123")
        #expect(request.queryItems["session_id"] == nil)
    }

    @Test("TVSeriesAddRatingRequest with guest session ID is a POST with the rating body")
    func addRatingMethodAndBody() {
        let request = TVSeriesAddRatingRequest(rating: 7.5, tvSeriesID: 1399, guestSessionID: "guest123")

        #expect(request.method == .post)
        #expect(request.body == RatingBody(value: 7.5))
    }

    @Test("TVSeriesDeleteRatingRequest with guest session ID has the TV series rating path")
    func deleteRatingPath() {
        let request = TVSeriesDeleteRatingRequest(tvSeriesID: 1399, guestSessionID: "guest123")

        #expect(request.path == "/tv/1399/rating")
    }

    @Test("TVSeriesDeleteRatingRequest with guest session ID sets only guest_session_id")
    func deleteRatingQueryItemsContainsOnlyGuestSessionID() {
        let request = TVSeriesDeleteRatingRequest(tvSeriesID: 1399, guestSessionID: "guest123")

        #expect(request.queryItems.count == 1)
        #expect(request.queryItems["guest_session_id"] == "guest123")
        #expect(request.queryItems["session_id"] == nil)
    }

    @Test("TVSeriesDeleteRatingRequest with guest session ID is a DELETE with no body")
    func deleteRatingMethodAndBody() {
        let request = TVSeriesDeleteRatingRequest(tvSeriesID: 1399, guestSessionID: "guest123")

        #expect(request.method == .delete)
        #expect(request.body == nil)
    }

}
