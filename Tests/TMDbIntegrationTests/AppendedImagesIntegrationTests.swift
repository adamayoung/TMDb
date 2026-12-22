//
//  AppendedImagesIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// `language` filters images appended to a details request, so on its own it
/// drops every image TMDb has no language for (#555).
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.images),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct AppendedImagesIntegrationTests {

    private let movieID = 550 // Fight Club
    private let tvSeriesID = 1399 // Game of Thrones

    private let client = CredentialHelper.shared.makeClient()

    @Test(
        "movie details include images without a language",
        arguments: [("en", "en"), ("pt-BR", "pt")]
    )
    func movieDetails(language: String, languageCode: String) async throws {
        let result = try await client.movies.details(
            forMovie: movieID,
            appending: .images,
            language: language
        )

        let images = try #require(result.images)
        #expect(images.backdrops.contains { $0.languageCode == nil })
        #expect(images.posters.contains { $0.languageCode == languageCode })
    }

    @Test("TV series details include images without a language")
    func tvSeriesDetails() async throws {
        let result = try await client.tvSeries.details(
            forTVSeries: tvSeriesID,
            appending: .images,
            language: "en"
        )

        let images = try #require(result.images)
        #expect(images.backdrops.contains { $0.languageCode == nil })
        #expect(images.backdrops.contains { $0.languageCode == "en" })
    }

    @Test("TV season details include images without a language")
    func tvSeasonDetails() async throws {
        let result = try await client.tvSeasons.details(
            forSeason: 1,
            inTVSeries: tvSeriesID,
            appending: .images,
            language: "en"
        )

        let images = try #require(result.images)
        #expect(images.posters.contains { $0.languageCode == nil })
        #expect(images.posters.contains { $0.languageCode == "en" })
    }

    @Test("TV episode details include images without a language")
    func tvEpisodeDetails() async throws {
        let result = try await client.tvEpisodes.details(
            forEpisode: 1,
            inSeason: 1,
            inTVSeries: tvSeriesID,
            appending: .images,
            language: "en"
        )

        let images = try #require(result.images)
        #expect(images.stills.contains { $0.languageCode == nil })
    }

}
