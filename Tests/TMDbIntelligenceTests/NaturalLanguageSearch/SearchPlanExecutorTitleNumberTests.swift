//
//  SearchPlanExecutorTitleNumberTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Searching again with a title's number in its other spelling, because TMDb's
/// search for "Die Hard II" does not return "Die Hard 2".
///
@Suite("SearchPlanExecutor title number")
struct SearchPlanExecutorTitleNumberTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private func resolve(
        _ title: String,
        from moviesByQuery: [String: [MovieListItem]]
    ) async throws -> SearchPlanExecutor.ResolvedShow? {
        dataSource.searchMoviesHandler = { moviesByQuery[$0] ?? [] }
        return try await SearchPlanExecutor(dataSource: dataSource).resolveShow(title: title, mediaType: .movie)
    }

    @Test("a title with no exact match is searched again with its number respelled", arguments: [
        ("Die Hard II", "Die Hard 2"),
        ("Halloween 2", "Halloween II"),
        ("Friday the 13th part iii", "Friday the 13th part 3"),
        ("Paddington II!", "Paddington 2!"),
        ("Die Hard II: Die Harder", "Die Hard 2: Die Harder")
    ])
    func searchesOtherSpelling(_ title: String, respelled: String) async throws {
        let show = try await resolve(title, from: [
            title: [NLSFixture.movie(id: 1, title: "Something Else", votes: 7050)],
            respelled: [NLSFixture.movie(id: 2, title: respelled, votes: 6797)]
        ])

        #expect(dataSource.searchMoviesQueries == [title, respelled])
        #expect(show == .movie(2))
    }

    @Test("a title with an exact match is searched once")
    func exactMatchIsSearchedOnce() async throws {
        let show = try await resolve("Rocky 2", from: [
            "Rocky 2": [NLSFixture.movie(id: 1, title: "Rocky II")]
        ])

        #expect(dataSource.searchMoviesQueries == ["Rocky 2"])
        #expect(show == .movie(1))
    }

    @Test("a title without a number after its first word is searched once", arguments: [
        "Jaws", "X", "10", "The X Factor", "V for Vendetta", "Catch-22", "Super 40", "Ocean's Twelve"
    ])
    func titleWithoutNumberIsSearchedOnce(_ title: String) async throws {
        let show = try await resolve(title, from: [:])

        #expect(dataSource.searchMoviesQueries == [title])
        #expect(show == nil)
    }

    @Test("an obscure exact match in the other spelling loses to a well-known first pick")
    func obscureRespelledMatchLosesToWellKnownPick() async throws {
        let show = try await resolve("Matrix 2", from: [
            "Matrix 2": [NLSFixture.movie(id: 604, title: "The Matrix Reloaded", votes: 12714)],
            "Matrix II": [NLSFixture.movie(id: 1_456_523, title: "Matrix II", votes: 0)]
        ])

        #expect(show == .movie(604))
    }

    @Test("a little-known exact match in the other spelling beats a little-known first pick")
    func littleKnownRespelledMatchBeatsLittleKnownPick() async throws {
        let show = try await resolve("Blackadder 2", from: [
            "Blackadder 2": [NLSFixture.movie(id: 1, title: "Blackadder", votes: 601)],
            "Blackadder II": [NLSFixture.movie(id: 2, title: "Blackadder II", votes: 3)]
        ])

        #expect(show == .movie(2))
    }

    @Test("the first search's pick stands when the other spelling matches no better")
    func firstPickStandsWithoutBetterMatch() async throws {
        let show = try await resolve("Alien 2", from: [
            "Alien 2": [NLSFixture.movie(id: 1, title: "Alien 2: On Earth", votes: 83)],
            "Alien II": [NLSFixture.movie(id: 2, title: "Aliens", votes: 11544)]
        ])

        #expect(show == .movie(1))
    }

    @Test("the other spelling's pick is used when the first search finds nothing")
    func otherSpellingIsUsedWhenFirstFindsNothing() async throws {
        let show = try await resolve("Avatar II", from: [
            "Avatar 2": [NLSFixture.movie(id: 1, title: "Avatar: The Way of Water", votes: 15089)]
        ])

        #expect(show == .movie(1))
    }

    @Test("a year after the number still picks the release from that year")
    func yearAfterNumberPicksRelease() async throws {
        let show = try await resolve("Halloween 2 2009", from: [
            "Halloween II": [
                NLSFixture.movie(id: 11281, title: "Halloween II", year: 1981, votes: 2410),
                NLSFixture.movie(id: 24150, title: "Halloween II", year: 2009, votes: 1627)
            ]
        ])

        #expect(dataSource.searchMoviesQueries == ["Halloween 2 2009", "Halloween 2", "Halloween II"])
        #expect(show == .movie(24150))
    }

    @Test("a release year the prompt gave also picks the release in the other spelling")
    func releaseYearPicksReleaseInOtherSpelling() async throws {
        dataSource.searchMoviesHandler = { query in
            query == "Halloween II"
                ? [
                    NLSFixture.movie(id: 11281, title: "Halloween II", year: 1981, votes: 2410),
                    NLSFixture.movie(id: 24150, title: "Halloween II", year: 2009, votes: 1627)
                ]
                : []
        }

        let show = try await SearchPlanExecutor(dataSource: dataSource)
            .resolveShow(title: "Halloween 2", mediaType: .movie, released: (from: 2009, to: 2009))

        #expect(show == .movie(24150))
    }

}
