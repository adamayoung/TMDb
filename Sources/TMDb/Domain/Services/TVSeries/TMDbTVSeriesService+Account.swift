//
//  TMDbTVSeriesService+Account.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension TMDbTVSeriesService {

    func accountStates(forTVSeries tvSeriesID: TVSeries.ID, session: Session) async throws(TMDbError)
    -> AccountStates {
        let request = TVSeriesAccountStatesRequest(id: tvSeriesID, sessionID: session.sessionID)

        return try await apiClient.perform(request)
    }

    func addRating(
        _ rating: Double,
        toTVSeries tvSeriesID: TVSeries.ID,
        session: Session
    ) async throws(TMDbError) {
        try rating.validateAsRating()

        let request = TVSeriesAddRatingRequest(
            rating: rating,
            tvSeriesID: tvSeriesID,
            sessionID: session.sessionID
        )

        _ = try await apiClient.perform(request)
    }

    func deleteRating(forTVSeries tvSeriesID: TVSeries.ID, session: Session) async throws(TMDbError) {
        let request = TVSeriesDeleteRatingRequest(tvSeriesID: tvSeriesID, sessionID: session.sessionID)

        _ = try await apiClient.perform(request)
    }

    func addRating(
        _ rating: Double,
        toTVSeries tvSeriesID: TVSeries.ID,
        guestSession: GuestSession
    ) async throws(TMDbError) {
        try rating.validateAsRating()
        try guestSession.validate()

        let request = TVSeriesAddRatingRequest(
            rating: rating,
            tvSeriesID: tvSeriesID,
            guestSessionID: guestSession.guestSessionID
        )

        _ = try await apiClient.perform(request)
    }

    func deleteRating(forTVSeries tvSeriesID: TVSeries.ID, guestSession: GuestSession) async throws(TMDbError) {
        try guestSession.validate()

        let request = TVSeriesDeleteRatingRequest(
            tvSeriesID: tvSeriesID,
            guestSessionID: guestSession.guestSessionID
        )

        _ = try await apiClient.perform(request)
    }

}
