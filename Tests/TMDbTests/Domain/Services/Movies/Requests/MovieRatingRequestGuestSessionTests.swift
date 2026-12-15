//
//  MovieRatingRequestGuestSessionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.requests, .movie))
struct MovieRatingRequestGuestSessionTests {

    @Test("AddMovieRatingRequest with guest session ID has the movie rating path")
    func addRatingPath() {
        let request = AddMovieRatingRequest(rating: 7.5, movieID: 550, guestSessionID: "guest123")

        #expect(request.path == "/movie/550/rating")
    }

    @Test("AddMovieRatingRequest with guest session ID sets only guest_session_id")
    func addRatingQueryItemsContainsOnlyGuestSessionID() {
        let request = AddMovieRatingRequest(rating: 7.5, movieID: 550, guestSessionID: "guest123")

        #expect(request.queryItems.count == 1)
        #expect(request.queryItems["guest_session_id"] == "guest123")
        #expect(request.queryItems["session_id"] == nil)
    }

    @Test("AddMovieRatingRequest with guest session ID is a POST with the rating body")
    func addRatingMethodAndBody() {
        let request = AddMovieRatingRequest(rating: 7.5, movieID: 550, guestSessionID: "guest123")

        #expect(request.method == .post)
        #expect(request.body == AddMovieRatingRequest.Body(value: 7.5))
    }

    @Test("AddMovieRatingRequest with guest session ID differs from one with the same user session ID")
    func addRatingGuestAndUserRequestsDiffer() {
        let guestRequest = AddMovieRatingRequest(rating: 7.5, movieID: 550, guestSessionID: "abc")
        let userRequest = AddMovieRatingRequest(rating: 7.5, movieID: 550, sessionID: "abc")

        #expect(guestRequest != userRequest)
    }

    @Test("DeleteMovieRatingRequest with guest session ID has the movie rating path")
    func deleteRatingPath() {
        let request = DeleteMovieRatingRequest(movieID: 550, guestSessionID: "guest123")

        #expect(request.path == "/movie/550/rating")
    }

    @Test("DeleteMovieRatingRequest with guest session ID sets only guest_session_id")
    func deleteRatingQueryItemsContainsOnlyGuestSessionID() {
        let request = DeleteMovieRatingRequest(movieID: 550, guestSessionID: "guest123")

        #expect(request.queryItems.count == 1)
        #expect(request.queryItems["guest_session_id"] == "guest123")
        #expect(request.queryItems["session_id"] == nil)
    }

    @Test("DeleteMovieRatingRequest with guest session ID is a DELETE with no body")
    func deleteRatingMethodAndBody() {
        let request = DeleteMovieRatingRequest(movieID: 550, guestSessionID: "guest123")

        #expect(request.method == .delete)
        #expect(request.body == nil)
    }

}
