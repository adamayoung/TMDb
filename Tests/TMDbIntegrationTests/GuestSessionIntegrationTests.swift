//
//  GuestSessionIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(
    .integrationGate,
    .serialized,
    .tags(.guestSession),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct GuestSessionIntegrationTests {

    var client: TMDbClient!

    init() {
        self.client = CredentialHelper.shared.makeClient()
    }

    @Test(
        "rated movies for guest session",
        .disabled("TMDb guest_session/rated/movies endpoint returns HTTP 500")
    )
    func ratedMoviesForGuestSession() async throws {
        let guestSession =
            try await client.authentication.guestSession()
        let guestSessionID =
            guestSession.guestSessionID

        do {
            let movieList =
                try await client.guestSessions.ratedMovies(
                    guestSessionID: guestSessionID
                )
            #expect(movieList.results.isEmpty)
        } catch {
            guard case .notFound = error else {
                throw error
            }
            // TMDb API returns 404 for guest sessions
            // with no rated content, which is expected.
        }
    }

    @Test(
        "rated TV series for guest session",
        .disabled("TMDb guest_session/rated/tv endpoint returns HTTP 500")
    )
    func ratedTVSeriesForGuestSession() async throws {
        let guestSession =
            try await client.authentication.guestSession()
        let guestSessionID =
            guestSession.guestSessionID

        do {
            let tvSeriesList =
                try await client.guestSessions.ratedTVSeries(
                    guestSessionID: guestSessionID
                )
            #expect(tvSeriesList.results.isEmpty)
        } catch {
            guard case .notFound = error else {
                throw error
            }
            // TMDb API returns 404 for guest sessions
            // with no rated content, which is expected.
        }
    }

    @Test(
        "rated TV episodes for guest session",
        .disabled("TMDb guest_session/rated/tv/episodes endpoint returns HTTP 500")
    )
    func ratedTVEpisodesForGuestSession() async throws {
        let guestSession =
            try await client.authentication.guestSession()
        let guestSessionID =
            guestSession.guestSessionID

        do {
            let tvEpisodeList =
                try await client.guestSessions.ratedTVEpisodes(
                    guestSessionID: guestSessionID
                )
            #expect(tvEpisodeList.results.isEmpty)
        } catch {
            guard case .notFound = error else {
                throw error
            }
            // TMDb API returns 404 for guest sessions
            // with no rated content, which is expected.
        }
    }

    /// Rating is what a guest session exists for: the rating writes take the guest
    /// session's id as `guest_session_id`. The rated list is read back with
    /// `eventually` because the write is not read-after-write consistent: straight
    /// after the write, the guest's rated list can still 404 as if it had none.
    @Test("guest session can add and delete a movie rating")
    func guestSessionCanAddAndDeleteMovieRating() async throws {
        let movieID = 550
        let guestSession = try await client.authentication.guestSession()

        try await client.movies.addRating(7.5, toMovie: movieID, guestSession: guestSession)

        let ratedMovieIDs = try await eventually {
            try await Self.idsOrEmptyIfNotFound {
                try await client.guestSessions.ratedMovies(guestSessionID: guestSession.guestSessionID)
                    .results.map(\.id)
            }
        } until: { ids in
            ids.contains(movieID)
        }
        #expect(ratedMovieIDs.contains(movieID))

        try await client.movies.deleteRating(forMovie: movieID, guestSession: guestSession)
    }

    @Test("guest session can add and delete a TV series rating")
    func guestSessionCanAddAndDeleteTVSeriesRating() async throws {
        let tvSeriesID = 1399
        let guestSession = try await client.authentication.guestSession()

        try await client.tvSeries.addRating(7.5, toTVSeries: tvSeriesID, guestSession: guestSession)

        let ratedTVSeriesIDs = try await eventually {
            try await Self.idsOrEmptyIfNotFound {
                try await client.guestSessions.ratedTVSeries(guestSessionID: guestSession.guestSessionID)
                    .results.map(\.id)
            }
        } until: { ids in
            ids.contains(tvSeriesID)
        }
        #expect(ratedTVSeriesIDs.contains(tvSeriesID))

        try await client.tvSeries.deleteRating(forTVSeries: tvSeriesID, guestSession: guestSession)
    }

    @Test("guest session can add and delete a TV episode rating")
    func guestSessionCanAddAndDeleteTVEpisodeRating() async throws {
        let tvSeriesID = 1399
        let guestSession = try await client.authentication.guestSession()

        try await client.tvEpisodes.addRating(
            7.5,
            toEpisode: 1,
            inSeason: 1,
            inTVSeries: tvSeriesID,
            guestSession: guestSession
        )

        let ratedShowIDs = try await eventually {
            try await Self.idsOrEmptyIfNotFound {
                try await client.guestSessions.ratedTVEpisodes(guestSessionID: guestSession.guestSessionID)
                    .results.compactMap(\.showID)
            }
        } until: { ids in
            ids.contains(tvSeriesID)
        }
        #expect(ratedShowIDs.contains(tvSeriesID))

        try await client.tvEpisodes.deleteRating(
            forEpisode: 1,
            inSeason: 1,
            inTVSeries: tvSeriesID,
            guestSession: guestSession
        )
    }

    /// The guest session id is a bearer-like credential, so a traversal here
    /// would have re-pointed a credentialed request at another endpoint. Both of
    /// these are refused on-device, before any request is sent.
    @Test("ratedMovies with an empty guest session ID is refused")
    func ratedMoviesWithEmptyGuestSessionIDIsRefused() async throws {
        let client = CredentialHelper.shared.makeClient()

        await #expect(throws: TMDbError.self) {
            _ = try await client.guestSessions.ratedMovies(guestSessionID: "")
        }
    }

    @Test("ratedMovies with a traversal guest session ID is refused")
    func ratedMoviesWithTraversalGuestSessionIDIsRefused() async throws {
        let client = CredentialHelper.shared.makeClient()

        await #expect(throws: TMDbError.self) {
            _ = try await client.guestSessions.ratedMovies(guestSessionID: "x/../../movie/550")
        }
    }

}

extension GuestSessionIntegrationTests {

    /// Reads a guest's rated ids, treating `notFound` as "none yet": TMDb answers
    /// 404 for a guest with no ratings, including for a few seconds after the
    /// first one is written.
    private static func idsOrEmptyIfNotFound(
        _ read: () async throws -> [Int]
    ) async throws -> [Int] {
        do {
            return try await read()
        } catch let error as TMDbError {
            guard case .notFound = error else {
                throw error
            }

            return []
        }
    }

}
