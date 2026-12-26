//
//  SearchPlanExecutorSequelTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Numbered sequels whose own title has no number in it. The movies, their order
/// and their vote counts are the live ones from 2026-12-26, trimmed to those that
/// decide the case. The results for "Rec 3" and "Thor 1", and every TV series, are
/// made up.
///
@Suite("SearchPlanExecutor sequel")
struct SearchPlanExecutorSequelTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private func resolve(
        _ title: String,
        movies: [MovieListItem] = [],
        tvSeries: [TVSeriesListItem] = []
    ) async throws -> SearchPlanExecutor.ResolvedShow? {
        dataSource.searchMoviesResult = movies
        dataSource.searchTVSeriesResult = tvSeries
        return try await SearchPlanExecutor(dataSource: dataSource).resolveShow(title: title, mediaType: nil)
    }

    @Test("a sequel beats the better-known first film", arguments: ["Thor 3", "Thor III", "Thor Three"])
    func sequelBeatsFirstFilm(_ title: String) async throws {
        let show = try await resolve(title, movies: [
            NLSFixture.movie(id: 284_053, title: "Thor: Ragnarok", votes: 23002),
            NLSFixture.movie(id: 10195, title: "Thor", votes: 23276)
        ])

        #expect(show == .movie(284_053))
    }

    @Test("a sequel beats a far better-known first film")
    func sequelBeatsFarBetterKnownFirstFilm() async throws {
        let show = try await resolve("Avatar 3", movies: [
            NLSFixture.movie(id: 83533, title: "Avatar: Fire and Ash", votes: 4880),
            NLSFixture.movie(id: 19995, title: "Avatar", votes: 35296)
        ])

        #expect(show == .movie(83533))
    }

    @Test("the best-known film of the series stands in for the first one", arguments: ["Avengers 3", "The Avengers 3"])
    func bestKnownFilmOfSeries(_ title: String) async throws {
        let show = try await resolve(title, movies: [
            NLSFixture.movie(id: 296_491, title: "3 Avengers", originalTitle: "Gli invincibili tre", votes: 18),
            NLSFixture.movie(id: 275_663, title: "The Three Avengers", originalTitle: "打出頭", votes: 7),
            NLSFixture.movie(id: 299_536, title: "Avengers: Infinity War", votes: 33771),
            NLSFixture.movie(id: 24428, title: "The Avengers", votes: 40847),
            NLSFixture.movie(id: 299_534, title: "Avengers: Endgame", votes: 29844)
        ])

        #expect(show == .movie(299_536))
    }

    @Test("a film with another number gives way to the sequel")
    func filmWithAnotherNumberGivesWay() async throws {
        let show = try await resolve("Shrek 3", movies: [
            NLSFixture.movie(id: 25523, title: "Shrek 3-D", votes: 306),
            NLSFixture.movie(id: 810, title: "Shrek the Third", votes: 10232),
            NLSFixture.movie(id: 809, title: "Shrek 2", votes: 14114),
            NLSFixture.movie(id: 83201, title: "Puss in Boots: The Three Diablos", votes: 558)
        ])

        #expect(show == .movie(810))
    }

    @Test("a film whose original title is the first film's gives way too")
    func originalTitleOfFirstFilmGivesWay() async throws {
        let show = try await resolve("Rec 3", movies: [
            NLSFixture.movie(id: 1, title: "Rec: The Outbreak", originalTitle: "Rec", votes: 4000),
            NLSFixture.movie(id: 2, title: "Rec: Genesis", votes: 1500)
        ])

        #expect(show == .movie(2))
    }

    @Test("TMDb's first result replaces the first film even when its title is unlike the series'")
    func firstResultReplacesFirstFilm() async throws {
        let show = try await resolve("Star Wars V", movies: [
            NLSFixture.movie(id: 1891, title: "The Empire Strikes Back", votes: 19353),
            NLSFixture.movie(id: 11, title: "Star Wars", votes: 23412),
            NLSFixture.movie(id: 140_607, title: "Star Wars: The Force Awakens", votes: 21315)
        ])

        #expect(show == .movie(1891))
    }

    @Test("a film nobody knows does not replace the first film")
    func obscureFilmDoesNotReplaceFirstFilm() async throws {
        let show = try await resolve("The Thing 2", movies: [
            NLSFixture.movie(id: 30959, title: "The Thing with Two Heads", votes: 49),
            NLSFixture.movie(id: 1091, title: "The Thing", votes: 3438)
        ])

        #expect(show == .movie(1091))
    }

    @Test("an unrelated film does not replace one with another number")
    func unrelatedFilmDoesNotReplace() async throws {
        let show = try await resolve("Ocean's 3", movies: [
            NLSFixture.movie(id: 298, title: "Ocean's Thirteen", votes: 7299),
            NLSFixture.movie(id: 205_775, title: "In the Heart of the Sea", votes: 4611)
        ])

        #expect(show == .movie(298))
    }

    @Test("the number 1 means the first film")
    func numberOneIsFirstFilm() async throws {
        let show = try await resolve("Thor 1", movies: [
            NLSFixture.movie(id: 284_053, title: "Thor: Ragnarok", votes: 23002),
            NLSFixture.movie(id: 10195, title: "Thor", votes: 23276)
        ])

        #expect(show == .movie(10195))
    }

    @Test("a numbered film with only the series' title is kept when no later film is found")
    func numberedFilmWithSeriesTitleIsKept() async throws {
        let starWars = try await resolve("Star Wars 4", movies: [
            NLSFixture.movie(id: 11, title: "Star Wars", votes: 23413),
            NLSFixture.movie(id: 1891, title: "The Empire Strikes Back", votes: 19353),
            NLSFixture.movie(id: 1892, title: "Return of the Jedi", votes: 17750)
        ])
        let rambo = try await resolve("Rambo 4", movies: [NLSFixture.movie(id: 7555, title: "Rambo", votes: 4556)])

        #expect(starWars == .movie(11))
        #expect(rambo == .movie(7555))
    }

    @Test("a film that matches on a title the result does not carry is kept")
    func alternativeTitleIsKept() async throws {
        let show = try await resolve("X-Men 2", movies: [
            NLSFixture.movie(id: 758_075, title: "X-MEN 2 - Wolverine's story", votes: 9),
            NLSFixture.movie(id: 76170, title: "The Wolverine", votes: 10846),
            NLSFixture.movie(id: 36658, title: "X2", votes: 11527)
        ])

        #expect(show == .movie(36658))
    }

    @Test("a series with a number after it stays the series, because the number is its season")
    func seriesKeepsNumber() async throws {
        let show = try await resolve("Fargo 2", tvSeries: [
            NLSFixture.tvSeries(id: 60622, name: "Fargo", votes: 3596),
            NLSFixture.tvSeries(id: 1, name: "Fargo: Another Story", votes: 3000)
        ])

        #expect(show == .tvSeries(60622))
    }

    @Test("the sequel is still a movie when a series of the same name has more votes than it")
    func sequelKeepsFirstFilmsPlaceAgainstSeries() async throws {
        let show = try await resolve(
            "Avatar 3",
            movies: [
                NLSFixture.movie(id: 83533, title: "Avatar: Fire and Ash", votes: 4880),
                NLSFixture.movie(id: 19995, title: "Avatar", votes: 35296)
            ],
            tvSeries: [NLSFixture.tvSeries(id: 246, name: "Avatar: The Last Airbender", votes: 5500)]
        )

        #expect(show == .movie(83533))
    }

}
