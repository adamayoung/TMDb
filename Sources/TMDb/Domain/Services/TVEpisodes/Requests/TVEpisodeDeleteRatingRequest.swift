//
//  TVEpisodeDeleteRatingRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TVEpisodeDeleteRatingRequest: DecodableAPIRequest<SuccessResult> {

    convenience init(
        episodeNumber: Int,
        seasonNumber: Int,
        tvSeriesID: TVSeries.ID,
        sessionID: String
    ) {
        self.init(
            episodeNumber: episodeNumber,
            seasonNumber: seasonNumber,
            tvSeriesID: tvSeriesID,
            credential: .user(sessionID: sessionID)
        )
    }

    convenience init(
        episodeNumber: Int,
        seasonNumber: Int,
        tvSeriesID: TVSeries.ID,
        guestSessionID: String
    ) {
        self.init(
            episodeNumber: episodeNumber,
            seasonNumber: seasonNumber,
            tvSeriesID: tvSeriesID,
            credential: .guest(guestSessionID: guestSessionID)
        )
    }

    private init(
        episodeNumber: Int,
        seasonNumber: Int,
        tvSeriesID: TVSeries.ID,
        credential: RatingSessionCredential
    ) {
        let path = "/tv/\(tvSeriesID)"
            + "/season/\(seasonNumber)"
            + "/episode/\(episodeNumber)/rating"

        super.init(
            path: path,
            queryItems: credential.queryItems,
            method: .delete
        )
    }

}
