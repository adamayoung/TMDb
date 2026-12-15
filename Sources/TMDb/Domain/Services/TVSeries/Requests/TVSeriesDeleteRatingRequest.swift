//
//  TVSeriesDeleteRatingRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TVSeriesDeleteRatingRequest: DecodableAPIRequest<SuccessResult> {

    convenience init(tvSeriesID: TVSeries.ID, sessionID: String) {
        self.init(tvSeriesID: tvSeriesID, credential: .user(sessionID: sessionID))
    }

    convenience init(tvSeriesID: TVSeries.ID, guestSessionID: String) {
        self.init(tvSeriesID: tvSeriesID, credential: .guest(guestSessionID: guestSessionID))
    }

    private init(tvSeriesID: TVSeries.ID, credential: RatingSessionCredential) {
        let path = "/tv/\(tvSeriesID)/rating"

        super.init(path: path, queryItems: credential.queryItems, method: .delete)
    }

}
