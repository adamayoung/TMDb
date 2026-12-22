//
//  AccountStatesIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

/// Reads account states without writing to the account.
///
/// Nothing here asserts whether a title is rated: that depends on the account
/// the credentials belong to. Decoding at all is the check, because TMDb sends
/// `"rated": false`, not `null`, for an unrated title (#552).
@Suite(
    .integrationGate,
    .serialized,
    .tags(.account),
    .enabled(if: CredentialHelper.shared.hasAPIKey && CredentialHelper.shared.hasCredential)
)
struct AccountStatesIntegrationTests {

    private let client = CredentialHelper.shared.makeClient()

    @Test("account states for a movie and a TV series")
    func accountStates() async throws {
        let session = try await TMDbSessionHelper.shared.createSession()

        do {
            let movie = try await client.movies.accountStates(forMovie: 550, session: session)
            #expect(movie.id == 550)

            let tvSeries = try await client.tvSeries.accountStates(forTVSeries: 1399, session: session)
            #expect(tvSeries.id == 1399)
        } catch {
            try? await TMDbSessionHelper.shared.delete(session: session)
            throw error
        }

        try? await TMDbSessionHelper.shared.delete(session: session)
    }

}
