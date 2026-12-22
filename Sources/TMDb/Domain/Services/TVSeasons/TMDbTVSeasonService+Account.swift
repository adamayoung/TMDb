//
//  TMDbTVSeasonService+Account.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension TMDbTVSeasonService {

    func accountStates(
        forSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        session: Session
    ) async throws(TMDbError) -> TVSeasonAccountStates {
        let request = TVSeasonAccountStatesRequest(
            seasonNumber: seasonNumber,
            tvSeriesID: tvSeriesID,
            sessionID: session.sessionID
        )

        return try await apiClient.perform(request)
    }

}
