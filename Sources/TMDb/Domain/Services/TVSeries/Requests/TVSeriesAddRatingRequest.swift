//
//  TVSeriesAddRatingRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TVSeriesAddRatingRequest: CodableAPIRequest<RatingBody, SuccessResult> {

    convenience init(rating: Double, tvSeriesID: TVSeries.ID, sessionID: String) {
        self.init(rating: rating, tvSeriesID: tvSeriesID, credential: .user(sessionID: sessionID))
    }

    convenience init(rating: Double, tvSeriesID: TVSeries.ID, guestSessionID: String) {
        self.init(rating: rating, tvSeriesID: tvSeriesID, credential: .guest(guestSessionID: guestSessionID))
    }

    private init(rating: Double, tvSeriesID: TVSeries.ID, credential: RatingSessionCredential) {
        let path = "/tv/\(tvSeriesID)/rating"
        let body = RatingBody(value: rating)

        super.init(path: path, queryItems: credential.queryItems, method: .post, body: body)
    }

}

struct RatingBody: Encodable, Equatable {

    let value: Double

}
