//
//  SearchPlanExecutorDescribedTitleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Titles typed with words that describe them, as in "the 1984 Dune". The names,
/// years and vote counts are TMDb's on 2026-12-26.
///
@Suite("SearchPlanExecutor described titles")
struct SearchPlanExecutorDescribedTitleTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(dataSource: dataSource)
    }

    private static let dunes = [
        NLSFixture.movie(id: 2021, title: "Dune", year: 2021, votes: 16453),
        NLSFixture.movie(id: 1984, title: "Dune", year: 1984, votes: 3696),
        NLSFixture.movie(id: 2020, title: "Dune", year: 2020, votes: 37),
        NLSFixture.movie(id: 1989, title: "Dune", year: 1980, votes: 3)
    ]

    /// Answers a movie search for exactly these titles and nothing else, as TMDb does
    /// for most described titles.
    private func stubMovies(_ results: [String: [MovieListItem]]) {
        dataSource.searchMoviesHandler = { results[$0] ?? [] }
    }

    private func resolve(_ title: String, mediaType: SearchPlan.MediaType? = nil) async throws
    -> SearchPlanExecutor.ResolvedShow? {
        try await executor.resolveShow(title: title, mediaType: mediaType)
    }

    @Test("a year in front picks the release from that year")
    func leadingYear() async throws {
        stubMovies(["Dune": Self.dunes])

        #expect(try await resolve("the 1984 Dune") == .movie(1984))
        #expect(dataSource.searchMoviesQueries == ["the 1984 Dune", "Dune"])
    }

    @Test("the original is the earliest known release, not the earliest of all")
    func original() async throws {
        stubMovies([
            "the original Dune": [NLSFixture.movie(id: 7, title: "The Original Three Tenors Concert", votes: 4)],
            "Dune": Self.dunes
        ])

        #expect(try await resolve("the original Dune") == .movie(1984))
    }

    @Test("the new one and the remake are the latest known release", arguments: [
        "the new Nosferatu", "the remake of Nosferatu"
    ])
    func latest(_ title: String) async throws {
        stubMovies(["Nosferatu": [
            NLSFixture.movie(id: 1922, title: "Nosferatu", year: 1922, votes: 2633),
            NLSFixture.movie(id: 2024, title: "Nosferatu", year: 2024, votes: 4299),
            NLSFixture.movie(id: 2025, title: "Nosferatu", year: 2025, votes: 1),
            NLSFixture.movie(id: 1979, title: "Nosferatu the Vampyre", year: 2026, votes: 9000)
        ]])

        #expect(try await resolve(title) == .movie(2024))
    }

    @Test("the original and the remake are looked for among movies and series alike")
    func releaseAcrossKinds() async throws {
        stubMovies(["Battlestar Galactica": [
            NLSFixture.movie(id: 1, title: "Battlestar Galactica", year: 1979, votes: 227)
        ]])
        dataSource.searchTVSeriesResult = [
            NLSFixture.tvSeries(id: 2004, name: "Battlestar Galactica", year: 2004, votes: 1935),
            NLSFixture.tvSeries(id: 1978, name: "Battlestar Galactica", year: 1978, votes: 315)
        ]

        #expect(try await resolve("the original Battlestar Galactica") == .tvSeries(1978))
        #expect(try await resolve("the new Battlestar Galactica") == .tvSeries(2004))
    }

    @Test("an article in the title does not hide a release")
    func releaseIgnoresArticles() async throws {
        dataSource.searchTVSeriesResult = [
            NLSFixture.tvSeries(id: 2005, name: "The Office", year: 2005, votes: 5856),
            NLSFixture.tvSeries(id: 2001, name: "The Office", year: 2001, votes: 1044)
        ]

        #expect(try await resolve("the original Office") == .tvSeries(2001))
    }

    @Test("a title with only one release is that release")
    func onlyRelease() async throws {
        stubMovies(["Jaws": [
            NLSFixture.movie(id: 578, title: "Jaws", year: 1975, votes: 11000),
            NLSFixture.movie(id: 579, title: "Jaws 2", year: 1978, votes: 2400)
        ]])

        #expect(try await resolve("the original Jaws") == .movie(578))
        #expect(try await resolve("the new Jaws") == .movie(578))
    }

    @Test("a release with no date is not the earliest or the latest")
    func undatedRelease() async throws {
        stubMovies(["Scarface": [
            NLSFixture.movie(id: 1983, title: "Scarface", year: 1983, votes: 13857),
            NLSFixture.movie(id: 9, title: "Scarface", votes: 9000)
        ]])

        #expect(try await resolve("the original Scarface") == .movie(1983))
    }

    @Test("without a title of that exact name the best known one is used")
    func releaseWithoutExactTitle() async throws {
        stubMovies(["Harry Potter": [
            NLSFixture.movie(id: 672, title: "Harry Potter and the Chamber of Secrets", year: 2002, votes: 22000),
            NLSFixture.movie(id: 671, title: "Harry Potter and the Philosopher's Stone", year: 2001, votes: 28000)
        ]])

        #expect(try await resolve("the original Harry Potter") == .movie(671))
    }

    @Test("a year and a remake together pick the release from that year")
    func yearAndRemake() async throws {
        stubMovies(["Dune": Self.dunes])

        #expect(try await resolve("the 1984 remake of Dune") == .movie(1984))
    }

    @Test("a network or a kind picks the series", arguments: [
        "the Netflix show Dark", "Dark the series", "Dark (TV series)", "the Dark tv show"
    ])
    func series(_ title: String) async throws {
        stubMovies(["Dark": [NLSFixture.movie(id: 1, title: "Dark", year: 2010, votes: 90000)]])
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 70523, name: "Dark", year: 2017, votes: 8110)]

        #expect(try await resolve(title) == .tvSeries(70523))
        // The kind in the title corrects one the on-device model filled in.
        #expect(try await resolve(title, mediaType: .movie) == .tvSeries(70523))
    }

    @Test("a described title that ends in a number can be a sequel without one")
    func describedSequel() async throws {
        stubMovies(["Thor 3": [
            NLSFixture.movie(id: 1, title: "Thor", year: 2011, votes: 22075),
            NLSFixture.movie(id: 3, title: "Thor: Ragnarok", year: 2017, votes: 21637)
        ]])

        #expect(try await resolve("the movie Thor 3 again") == .movie(3))
    }

    @Test("a closing again is dropped")
    func again() async throws {
        stubMovies(["Alien": [NLSFixture.movie(id: 348, title: "Alien", year: 1979, votes: 15000)]])
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1, name: "My Guardian Alien", votes: 0)]

        #expect(try await resolve("Alien again") == .movie(348))
    }

    @Test("a decade at the end picks the release from that decade")
    func closingDecade() async throws {
        stubMovies(["Batman": [
            NLSFixture.movie(id: 268, title: "Batman", year: 1989, votes: 9053),
            NLSFixture.movie(id: 2661, title: "Batman", year: 1966, votes: 1133)
        ]])

        #expect(try await resolve("Batman 60s") == .movie(2661))
    }

    @Test("a title of the name as typed is kept, without another search", arguments: [
        "The New Mutants", "I Love the 80s", "Never Say Never again", "the truman show", "The Original Kings of Comedy"
    ])
    func exactTitle(_ title: String) async throws {
        stubMovies([title: [NLSFixture.movie(id: 1, title: title, votes: 50)]])

        #expect(try await resolve(title) == .movie(1))
        #expect(dataSource.searchMoviesQueries == [title])
    }

    @Test("a title of the name as typed that nobody knows gives way to the described one")
    func obscureExactTitle() async throws {
        stubMovies([
            "the Barbie movie": [NLSFixture.movie(id: 1, title: "The Barbie Movie", year: 2025, votes: 1)],
            "Barbie": [NLSFixture.movie(id: 346_698, title: "Barbie", year: 2023, votes: 10000)]
        ])

        #expect(try await resolve("the Barbie movie") == .movie(346_698))
    }

    @Test("a title of the name as typed that nobody knows is kept over one no better known")
    func obscureExactTitleIsKept() async throws {
        stubMovies([
            "the new arrivals": [NLSFixture.movie(id: 1, title: "The New Arrivals", votes: 2)],
            "arrivals": [NLSFixture.movie(id: 2, title: "Arrivals", year: 2016, votes: 90)]
        ])

        #expect(try await resolve("the new arrivals") == .movie(1))
    }

    @Test("a close match as typed is kept when the described title is not exact either")
    func closeMatchIsKept() async throws {
        stubMovies([
            "The New Adventures of Pippi": [
                NLSFixture.movie(id: 1, title: "The New Adventures of Pippi Longstocking", votes: 129)
            ],
            "Adventures of Pippi": [NLSFixture.movie(id: 2, title: "The Adventures of Pippi Longstocking", votes: 500)]
        ])

        #expect(try await resolve("The New Adventures of Pippi") == .movie(1))
    }

    @Test("a word such as new is kept when the title has it", arguments: [
        ("New Girl tv show", "New Girl"), ("the Netflix series New Amsterdam", "New Amsterdam")
    ])
    func wordInDescribedTitle(_ text: String, title: String) async throws {
        dataSource.searchTVSeriesResult = [
            NLSFixture.tvSeries(id: 1, name: "Girl", year: 2024, votes: 900),
            NLSFixture.tvSeries(id: 2, name: "Amsterdam", year: 2024, votes: 900),
            NLSFixture.tvSeries(id: 3, name: title, year: 2011, votes: 2000)
        ]

        #expect(try await resolve(text) == .tvSeries(3))
    }

    @Test("a well-known result for the title as typed is not lost to an obscure exact one")
    func obscureDescribedTitle() async throws {
        stubMovies([
            "the Mario movie": [
                NLSFixture.movie(id: 1, title: "The Super Mario Bros. Movie", year: 2023, votes: 11451)
            ],
            "Mario": [NLSFixture.movie(id: 2, title: "Mario", year: 2018, votes: 160)]
        ])

        #expect(try await resolve("the Mario movie") == .movie(1))
    }

    @Test("when the described title finds nothing the typed one's result is kept")
    func describedTitleFindsNothing() async throws {
        stubMovies(["the new thing": [NLSFixture.movie(id: 1, title: "A New Thing Entirely", votes: 3)]])

        #expect(try await resolve("the new thing") == .movie(1))
    }

}
