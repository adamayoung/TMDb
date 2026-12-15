//
//  DeleteMovieRatingRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class DeleteMovieRatingRequest: DecodableAPIRequest<SuccessResult> {

    convenience init(movieID: Movie.ID, sessionID: String) {
        self.init(movieID: movieID, credential: .user(sessionID: sessionID))
    }

    convenience init(movieID: Movie.ID, guestSessionID: String) {
        self.init(movieID: movieID, credential: .guest(guestSessionID: guestSessionID))
    }

    private init(movieID: Movie.ID, credential: RatingSessionCredential) {
        let path = "/movie/\(movieID)/rating"

        super.init(path: path, queryItems: credential.queryItems, method: .delete)
    }

}
