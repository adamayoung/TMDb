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
/// Searching again with a title's number spelled another way, because TMDb's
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
        ("Die Hard II: Die Harder", "Die Hard 2: Die Harder"),
        ("Fifty First Dates", "50 First Dates"),
        ("The Forty Year Old Virgin", "The 40 Year Old Virgin"),
        ("The Forty-Year-Old Virgin", "The 40 Year Old Virgin"),
        ("Twenty Eight Days Later", "28 Days Later"),
        ("Twenty-Eight Days Later", "28 Days Later"),
        ("Friday the Thirteenth Part Two", "Friday the Thirteenth Part 2")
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

    @Test("a title without a number to respell is searched once", arguments: [
        "Jaws", "X", "10", "The X Factor", "V for Vendetta", "Catch-22", "Super 40", "Nine", "The One", "Twenty One",
        "11 Minutes", "Someone Great"
    ])
    func titleWithoutNumberIsSearchedOnce(_ title: String) async throws {
        let show = try await resolve(title, from: [:])

        #expect(dataSource.searchMoviesQueries == [title])
        #expect(show == nil)
    }

    @Test("a number word is searched in digits, then in Roman numerals")
    func numberWordIsSearchedInDigitsThenNumerals() async throws {
        let show = try await resolve("Halloween Two", from: [
            "Halloween Two": [NLSFixture.movie(id: 442_062, title: "Goosebumps 2: Haunted Halloween", votes: 1710)],
            "Halloween 2": [NLSFixture.movie(id: 1, title: "Boo 2! A Madea Halloween", votes: 501)],
            "Halloween II": [NLSFixture.movie(id: 11281, title: "Halloween II", votes: 2410)]
        ])

        #expect(dataSource.searchMoviesQueries == ["Halloween Two", "Halloween 2", "Halloween II"])
        #expect(show == .movie(11281))
    }

    @Test("a number word found in digits is not searched in Roman numerals")
    func numberWordFoundInDigitsStops() async throws {
        let show = try await resolve("Apollo Thirteen", from: [
            "Apollo Thirteen": [NLSFixture.movie(id: 1_249_216, title: "Apollo 13: Survival", votes: 72)],
            "Apollo 13": [NLSFixture.movie(id: 568, title: "Apollo 13", votes: 6000)]
        ])

        #expect(dataSource.searchMoviesQueries == ["Apollo Thirteen", "Apollo 13"])
        #expect(show == .movie(568))
    }

    @Test("a number word is searched in digits beside a letter that is not a number")
    func letterBesideNumberWordIsKept() async throws {
        let show = try await resolve("Before I Turn Thirty", from: [
            "Before I Turn 30": [NLSFixture.movie(id: 1, title: "Before I Turn 30")]
        ])

        #expect(dataSource.searchMoviesQueries == ["Before I Turn Thirty", "Before I Turn 30"])
        #expect(show == .movie(1))
    }

    @Test("between two respelled searches the higher score wins")
    func respelledSearchesCompareOnScore() async throws {
        let show = try await resolve("Halloween Three", from: [
            "Halloween 3": [NLSFixture.movie(id: 9479, title: "The Nightmare Before Christmas", votes: 11082)],
            "Halloween III": [NLSFixture.movie(id: 10676, title: "Halloween III: Season of the Witch", votes: 1652)]
        ])

        #expect(show == .movie(10676))
    }

    @Test("neither respelled search replaces a well-known first pick with an obscure one")
    func obscureNumeralMatchForNumberWordLoses() async throws {
        let show = try await resolve("Matrix Two", from: [
            "Matrix Two": [NLSFixture.movie(id: 604, title: "The Matrix Reloaded", votes: 12717)],
            "Matrix 2": [NLSFixture.movie(id: 604, title: "The Matrix Reloaded", votes: 12717)],
            "Matrix II": [NLSFixture.movie(id: 1_456_523, title: "Matrix II", votes: 0)]
        ])

        #expect(show == .movie(604))
    }

    @Test("a year after a number word still picks the release from that year")
    func yearAfterNumberWordPicksRelease() async throws {
        let show = try await resolve("Halloween Two 2009", from: [
            "Halloween II": [
                NLSFixture.movie(id: 11281, title: "Halloween II", year: 1981, votes: 2410),
                NLSFixture.movie(id: 24150, title: "Halloween II", year: 2009, votes: 1627)
            ]
        ])

        #expect(show == .movie(24150))
    }

    @Test("an obscure exact match in the other spelling loses to a well-known first pick")
    func obscureRespelledMatchLosesToWellKnownPick() async throws {
        let show = try await resolve("Matrix 2", from: [
            "Matrix 2": [NLSFixture.movie(id: 604, title: "The Matrix Reloaded", votes: 12714)],
            "Matrix II": [NLSFixture.movie(id: 1_456_523, title: "Matrix II", votes: 0)]
        ])

        #expect(show == .movie(604))
    }

    @Test("a known film titled with the number in the other spelling beats a better-known first pick")
    func knownRespelledMatchBeatsBetterKnownPick() async throws {
        let show = try await resolve("Halloween 3", from: [
            "Halloween 3": [
                NLSFixture.movie(id: 1_036_066, title: "Once Halloween 3", votes: 1),
                NLSFixture.movie(id: 9479, title: "The Nightmare Before Christmas", votes: 11082)
            ],
            "Halloween III": [NLSFixture.movie(id: 10676, title: "Halloween III: Season of the Witch", votes: 1652)]
        ])

        #expect(show == .movie(10676))
    }

    @Test("a known film that does not carry the number does not replace the first pick")
    func knownLooseRespelledMatchLoses() async throws {
        let show = try await resolve("Star Wars 5", from: [
            "Star Wars 5": [NLSFixture.movie(id: 1891, title: "The Empire Strikes Back", votes: 19353)],
            "Star Wars V": [NLSFixture.movie(id: 11, title: "Star Wars", votes: 23412)]
        ])

        #expect(show == .movie(1891))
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
