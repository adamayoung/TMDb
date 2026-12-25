//
//  SearchPlanExecutorTitleRankingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Which search result a typed title resolves to. Unless a test sets up a tie,
/// its titles, IDs and vote counts are the live ones from 2026-12-25, trimmed to
/// the results that decide the case.
///
@Suite("SearchPlanExecutor title ranking")
struct SearchPlanExecutorTitleRankingTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(dataSource: dataSource)
    }

    private func resolve(
        _ title: String,
        movies: [MovieListItem] = [],
        tvSeries: [TVSeriesListItem] = []
    ) async throws -> SearchPlanExecutor.ResolvedShow? {
        dataSource.searchMoviesResult = movies
        dataSource.searchTVSeriesResult = tvSeries
        return try await executor.resolveShow(title: title, mediaType: nil)
    }

    @Test("a well-known longer title beats an obscure exact one")
    func wellKnownLongerTitleBeatsObscureExactOne() async throws {
        let show = try await resolve(
            "E.T",
            movies: [
                NLSFixture.movie(id: 601, title: "E.T. the Extra-Terrestrial", votes: 12557),
                NLSFixture.movie(id: 617_261, title: "The E.T. Journals", votes: 1),
                NLSFixture.movie(id: 1_066_612, title: "E.T.", votes: 1)
            ],
            tvSeries: [
                NLSFixture.tvSeries(id: 323_069, name: "E.T. - Edu e Tatá", votes: 0),
                NLSFixture.tvSeries(id: 1399, name: "Game of Thrones", votes: 28420)
            ]
        )

        #expect(show == .movie(601))
    }

    @Test("a known exact title beats a better-known longer one")
    func knownExactTitleBeatsBetterKnownLongerOne() async throws {
        let show = try await resolve("Mad Max", movies: [
            NLSFixture.movie(id: 76341, title: "Mad Max: Fury Road", votes: 25191),
            NLSFixture.movie(id: 9659, title: "Mad Max", votes: 5284)
        ])

        #expect(show == .movie(9659))
    }

    @Test("an exact title nobody has voted on beats a little-known longer one")
    func unvotedExactTitleBeatsLittleKnownLongerOne() async throws {
        let show = try await resolve("Precious", movies: [
            NLSFixture.movie(id: 384_737, title: "Precious Cargo", votes: 316),
            NLSFixture.movie(id: 1_660_499, title: "Precious", votes: 0)
        ])

        #expect(show == .movie(1_660_499))
    }

    @Test("a title missing only an article beats an obscure exact one")
    func titleMissingArticleBeatsObscureExactOne() async throws {
        let show = try await resolve("Godfather", movies: [
            NLSFixture.movie(id: 238, title: "The Godfather", votes: 24259),
            NLSFixture.movie(id: 863_931, title: "GodFather", votes: 22)
        ])

        #expect(show == .movie(238))
    }

    @Test("an exact title beats a slightly better-known one that adds an article")
    func exactTitleBeatsSlightlyBetterKnownArticleVariant() async throws {
        let show = try await resolve("Batman", movies: [
            NLSFixture.movie(id: 414_906, title: "The Batman", votes: 13148),
            NLSFixture.movie(id: 268, title: "Batman", votes: 9052)
        ])

        #expect(show == .movie(268))
    }

    @Test("a title that differs in accents and punctuation is exact")
    func foldedTitleIsExact() async throws {
        let show = try await resolve(
            "Shogun",
            movies: [NLSFixture.movie(id: 1_699_150, title: "Shogun", votes: 7)],
            tvSeries: [NLSFixture.tvSeries(id: 126_308, name: "Shōgun", votes: 2046)]
        )

        #expect(show == .tvSeries(126_308))
    }

    @Test("a well-known result TMDb matched on another title beats an obscure longer one")
    func wellKnownOtherResultBeatsObscureLongerTitle() async throws {
        let show = try await resolve("X-Men 2", movies: [
            NLSFixture.movie(id: 758_075, title: "X-MEN 2 - Wolverine's story", votes: 9),
            NLSFixture.movie(id: 36658, title: "X2", votes: 11526)
        ])

        #expect(show == .movie(36658))
    }

    @Test("a sequel typed with a digit beats a better-known unrelated result")
    func sequelInOtherNumeralsBeatsBetterKnownResult() async throws {
        let rocky = try await resolve("Rocky 2", movies: [
            NLSFixture.movie(id: 1_559_687, title: "Rocky Two", votes: 0),
            NLSFixture.movie(id: 480_530, title: "Creed II", votes: 6056),
            NLSFixture.movie(id: 1367, title: "Rocky II", votes: 5144)
        ])
        let evilDead = try await resolve("Evil Dead 2", movies: [
            NLSFixture.movie(id: 765, title: "Evil Dead II", votes: 3801),
            NLSFixture.movie(id: 766, title: "Army of Darkness", votes: 3820)
        ])

        #expect(rocky == .movie(1367))
        #expect(evilDead == .movie(765))
    }

    @Test("a film whose title spells out the typed number beats an obscure one with the digit")
    func spelledNumberBeatsObscureDigitNamesake() async throws {
        let show = try await resolve("Ocean's 11", movies: [
            NLSFixture.movie(id: 1_092_996, title: "Ocean's 11", votes: 0),
            NLSFixture.movie(id: 162_365, title: "The Ocean's 11 Story", votes: 5),
            NLSFixture.movie(id: 161, title: "Ocean's Eleven", votes: 13284),
            NLSFixture.movie(id: 299, title: "Ocean's Eleven", votes: 440)
        ])

        #expect(show == .movie(161))
    }

    @Test("a film typed by its original title beats an obscure one with that title")
    func originalTitleBeatsObscureNamesake() async throws {
        let show = try await resolve("La vita è bella", movies: [
            NLSFixture.movie(id: 637, title: "Life Is Beautiful", originalTitle: "La vita è bella", votes: 14541),
            NLSFixture.movie(id: 377_939, title: "La vita è bella", votes: 4)
        ])

        #expect(show == .movie(637))
    }

    @Test("a series typed by its original name beats an obscure one with that name")
    func originalNameBeatsObscureNamesake() async throws {
        let show = try await resolve("La Casa de Papel", tvSeries: [
            NLSFixture.tvSeries(id: 345_514, name: "La casa de papel", votes: 2),
            NLSFixture.tvSeries(id: 71446, name: "Money Heist", originalName: "La casa de papel", votes: 19885)
        ])

        #expect(show == .tvSeries(71446))
    }

    @Test("between a film and a series of the same name the better-known one wins")
    func betterKnownOfFilmAndSeriesWins() async throws {
        let film = try await resolve(
            "It",
            movies: [NLSFixture.movie(id: 346_364, title: "IT", votes: 21056)],
            tvSeries: [NLSFixture.tvSeries(id: 19614, name: "It", votes: 3442)]
        )
        let series = try await resolve(
            "Westworld",
            movies: [NLSFixture.movie(id: 2362, title: "Westworld", votes: 1576)],
            tvSeries: [NLSFixture.tvSeries(id: 63247, name: "Westworld", votes: 6573)]
        )

        #expect(film == .movie(346_364))
        #expect(series == .tvSeries(63247))
    }

    @Test("equally ranked results keep TMDb's order")
    func equallyRankedResultsKeepSearchOrder() async throws {
        let show = try await resolve("Dune", movies: [
            NLSFixture.movie(id: 1, title: "Dune"),
            NLSFixture.movie(id: 2, title: "Dune")
        ])

        #expect(show == .movie(1))
    }

    @Test("a film wins a tie with a series")
    func filmWinsTieWithSeries() async throws {
        let show = try await resolve(
            "Dune",
            movies: [NLSFixture.movie(id: 1, title: "Dune", votes: 5)],
            tvSeries: [NLSFixture.tvSeries(id: 2, name: "Dune", votes: 5)]
        )

        #expect(show == .movie(1))
    }

}
