//
//  V4AccountIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
import TMDb

///
/// Live coverage of the v4 account reads, against the real API.
///
/// Every endpoint is read once and must decode without dropping an item. The
/// rated endpoints are also checked with a seeded rating, because an account
/// with no ratings would otherwise never exercise the `account_rating` decode:
/// the suite converts the user token to a v3 session (the only way to *write*
/// a rating), rates a title, reads it back through v4, and removes the rating
/// again. A title the account had already rated is left untouched.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.account),
    .enabled(
        if: CredentialHelper.shared.hasAccessToken
            && CredentialHelper.shared.hasUserAccessToken
            && CredentialHelper.shared.v4AccountObjectID != nil
    )
)
struct V4AccountIntegrationTests {

    private let client: TMDbClient
    private let token: String
    private let accountObjectID: String

    init() throws {
        self.client = TMDbClient(
            bearerToken: CredentialHelper.shared.tmdbAccessToken,
            configuration: TMDbConfiguration(retry: .default)
        )
        self.token = CredentialHelper.shared.tmdbUserAccessToken
        self.accountObjectID = try #require(CredentialHelper.shared.v4AccountObjectID)
    }

    // MARK: - Reads

    @Test("favourites decode")
    func favourites() async throws {
        let movies = try await client.v4Account.favouriteMovies(
            forAccount: accountObjectID,
            page: 1,
            sortedBy: .createdAt(descending: true),
            language: "en-US",
            accessToken: token
        )
        let tvSeries = try await client.v4Account.favouriteTVSeries(
            forAccount: accountObjectID, accessToken: token
        )

        #expect(movies.droppedItemCount == 0)
        #expect(tvSeries.droppedItemCount == 0)
    }

    @Test("watchlists decode")
    func watchlists() async throws {
        let movies = try await client.v4Account.movieWatchlist(
            forAccount: accountObjectID, accessToken: token
        )
        let tvSeries = try await client.v4Account.tvSeriesWatchlist(
            forAccount: accountObjectID,
            page: 1,
            sortedBy: .createdAt(),
            language: nil,
            accessToken: token
        )

        #expect(movies.droppedItemCount == 0)
        #expect(tvSeries.droppedItemCount == 0)
    }

    @Test("personalised recommendations decode")
    func recommendations() async throws {
        let movies = try await client.v4Account.movieRecommendations(
            forAccount: accountObjectID, page: 1, language: "en-US", accessToken: token
        )
        let tvSeries = try await client.v4Account.tvSeriesRecommendations(
            forAccount: accountObjectID, accessToken: token
        )

        #expect(movies.droppedItemCount == 0)
        #expect(tvSeries.droppedItemCount == 0)
    }

    // MARK: - Ratings

    @Test("a movie rating reads back through v4 with its value")
    func ratedMovieReadsBack() async throws {
        let movieID = 550
        let existing = try await client.v4Account.allRatedMovies(
            forAccount: accountObjectID, accessToken: token
        ).first { $0.id == movieID }
        if let existing {
            // Already rated by the account's owner: read it, never overwrite it.
            #expect(existing.rating.value > 0)
            return
        }

        let session = try await client.authentication.createSession(withV4AccessToken: token)
        try await client.movies.addRating(8.5, toMovie: movieID, session: session)

        do {
            let page = try await eventually {
                try await client.v4Account.ratedMovies(forAccount: accountObjectID, accessToken: token)
            } until: { page in
                page.results.contains { $0.id == movieID }
            }

            #expect(page.droppedItemCount == 0)
            let rated = try #require(page.results.first { $0.id == movieID })
            #expect(rated.rating.value == 8.5)
            #expect(rated.movie.title.localizedCaseInsensitiveContains("Fight Club"))
        } catch {
            try? await client.movies.deleteRating(forMovie: movieID, session: session)
            throw error
        }

        try await client.movies.deleteRating(forMovie: movieID, session: session)
    }

    @Test("a TV series rating reads back through v4 with its value")
    func ratedTVSeriesReadsBack() async throws {
        let tvSeriesID = 1399
        let existing = try await client.v4Account.allRatedTVSeries(
            forAccount: accountObjectID, accessToken: token
        ).first { $0.id == tvSeriesID }
        if let existing {
            #expect(existing.rating.value > 0)
            return
        }

        let session = try await client.authentication.createSession(withV4AccessToken: token)
        try await client.tvSeries.addRating(9, toTVSeries: tvSeriesID, session: session)

        do {
            let page = try await eventually {
                try await client.v4Account.ratedTVSeries(forAccount: accountObjectID, accessToken: token)
            } until: { page in
                page.results.contains { $0.id == tvSeriesID }
            }

            #expect(page.droppedItemCount == 0)
            let rated = try #require(page.results.first { $0.id == tvSeriesID })
            #expect(rated.rating.value == 9)
        } catch {
            try? await client.tvSeries.deleteRating(forTVSeries: tvSeriesID, session: session)
            throw error
        }

        try await client.tvSeries.deleteRating(forTVSeries: tvSeriesID, session: session)
    }

}
