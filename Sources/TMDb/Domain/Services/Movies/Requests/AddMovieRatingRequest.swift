//
//  AddMovieRatingRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class AddMovieRatingRequest: CodableAPIRequest<AddMovieRatingRequest.Body, SuccessResult> {

    convenience init(rating: Double, movieID: Movie.ID, sessionID: String) {
        self.init(rating: rating, movieID: movieID, credential: .user(sessionID: sessionID))
    }

    convenience init(rating: Double, movieID: Movie.ID, guestSessionID: String) {
        self.init(rating: rating, movieID: movieID, credential: .guest(guestSessionID: guestSessionID))
    }

    private init(rating: Double, movieID: Movie.ID, credential: RatingSessionCredential) {
        let body = AddMovieRatingRequest.Body(value: rating)
        let path = "/movie/\(movieID)/rating"

        super.init(path: path, queryItems: credential.queryItems, body: body)
    }

}

extension AddMovieRatingRequest {

    struct Body: Encodable, Equatable {
        let value: Double
    }

}
