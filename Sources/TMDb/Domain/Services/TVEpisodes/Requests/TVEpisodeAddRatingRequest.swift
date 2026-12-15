//
//  TVEpisodeAddRatingRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TVEpisodeAddRatingRequest: CodableAPIRequest<RatingBody, SuccessResult> {

    convenience init(
        rating: Double,
        episodeNumber: Int,
        seasonNumber: Int,
        tvSeriesID: TVSeries.ID,
        sessionID: String
    ) {
        self.init(
            rating: rating,
            episodeNumber: episodeNumber,
            seasonNumber: seasonNumber,
            tvSeriesID: tvSeriesID,
            credential: .user(sessionID: sessionID)
        )
    }

    convenience init(
        rating: Double,
        episodeNumber: Int,
        seasonNumber: Int,
        tvSeriesID: TVSeries.ID,
        guestSessionID: String
    ) {
        self.init(
            rating: rating,
            episodeNumber: episodeNumber,
            seasonNumber: seasonNumber,
            tvSeriesID: tvSeriesID,
            credential: .guest(guestSessionID: guestSessionID)
        )
    }

    private init(
        rating: Double,
        episodeNumber: Int,
        seasonNumber: Int,
        tvSeriesID: TVSeries.ID,
        credential: RatingSessionCredential
    ) {
        let path = "/tv/\(tvSeriesID)"
            + "/season/\(seasonNumber)"
            + "/episode/\(episodeNumber)/rating"
        let body = RatingBody(value: rating)

        super.init(
            path: path,
            queryItems: credential.queryItems,
            method: .post,
            body: body
        )
    }

}
