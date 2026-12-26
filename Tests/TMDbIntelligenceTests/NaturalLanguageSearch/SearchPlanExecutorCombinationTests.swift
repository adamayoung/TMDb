//
//  SearchPlanExecutorCombinationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that name a studio, a title or a series of films beside other parts: "Marvel
/// movies directed by Taika Waititi" (issue #650).
///
@Suite("SearchPlanExecutor combinations")
struct SearchPlanExecutorCombinationTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let service: @Sendable (String) async throws -> NaturalLanguageSearchResult

    /// Ann Actor is 1, and is in films 11 and 12. Dee Rector is 2, and directed 11 and 13.
    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        let executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
        self.service = { prompt in
            let planner = NaturalLanguageSearchPlanGenerator(
                classifier: RuleBasedIntentClassifier(),
                personExtractor: MockPersonNameExtractor(),
                languageDetector: MockPromptLanguageDetector()
            )
            let plan = try #require(planner.confidentPlan(for: prompt) ?? planner.tentativePlan(for: prompt))
            return try await executor.execute(plan, prompt: prompt)
        }
        dataSource.movieGenresResult = [
            NLSFixture.genre(id: 27, name: "Horror"), NLSFixture.genre(id: 35, name: "Comedy")
        ]
        dataSource.searchPeopleHandler = { name in
            Self.people.filter { $0.name.lowercased().contains(name.lowercased()) }
        }
        dataSource.personMovieCrewCredits = [2: [11, 13].map {
            NLSFixture.crewCredit(movie: $0, job: "Director", department: "Directing")
        }]
        dataSource.personMovieCast = [1: [11, 12]]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 11, votes: 9000)]
    }

    private static let people = [
        NLSFixture.person(id: 1, name: "Ann Actor", knownFor: "Acting", popularity: 9),
        NLSFixture.person(id: 2, name: "Dee Rector", knownFor: "Directing", popularity: 9),
        NLSFixture.person(id: 3, name: "Christopher Dark", knownFor: "Acting", popularity: 0.4)
    ]

    /// A studio needs five well-known films to be one that people ask for.
    private func stub(companies: [ProductionCompany]) {
        dataSource.searchCompaniesResult = companies
        dataSource.discoverMoviesResult = (11 ... 16).map { NLSFixture.movie(id: $0, votes: 9000) }
    }

    private let marvel = [
        NLSFixture.company(id: 420, name: "Marvel Studios"), NLSFixture.company(id: 8, name: "Marvel Knights")
    ]

    /// The series "Jim Bold": films 11, 12 and 13, from the 90s, 2000s and 2010s.
    private func stubSeries() {
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 7, name: "Jim Bold Collection")]
        dataSource.collectionMovies = [7: [
            NLSFixture.movie(id: 11, title: "Goldtoe", genreIDs: [35], year: 1995, votes: 9000),
            NLSFixture.movie(id: 12, title: "Moonbreaker", year: 2005, votes: 8000),
            NLSFixture.movie(id: 13, title: "Skyrise", year: 2015, votes: 7000)
        ]]
    }

    // MARK: - Studios

    @Test("a studio and a director both filter the films")
    func studioAndDirector() async throws {
        stub(companies: marvel)

        let result = try await service("Marvel movies directed by Dee Rector")

        #expect(result.movies.map(\.id) == [11, 13])
        #expect(result.degradations.isEmpty)
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == [420, 8])
        #expect(filter.withCrew == [2] || filter.people == [2])
    }

    @Test("a studio and an actor both filter the films")
    func studioAndActor() async throws {
        stub(companies: marvel)

        _ = try await service("Marvel movies with Ann Actor")

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == [420, 8])
        #expect(filter.withCast == [1])
    }

    /// "Dark" is in the name of a company too, but it is not what that is called.
    @Test("one word beside a genre is a studio only when it has that name")
    func studioAndGenre() async throws {
        stub(companies: marvel)

        _ = try await service("Marvel horror movies")

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == [420])
        #expect(filter.genres == [27])
    }

    @Test("one word beside a genre that is nobody's name is reported, and the genre is answered")
    func wordAndGenre() async throws {
        stub(companies: [NLSFixture.company(id: 9, name: "Dark Castle Entertainment")])

        let result = try await service("Dark comedies")

        #expect(result.degradations == [.unresolvedPerson("Dark")])
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == nil)
        #expect(filter.people == nil)
        #expect(filter.genres == [35])
    }

    // MARK: - Series of films

    @Test("the films of a series are narrowed to those of a person", arguments: [
        ("Jim Bold movies directed by Dee Rector", [11, 13]), ("Jim Bold movies with Ann Actor", [11, 12]),
        ("Jim Bold movies with Ann Actor directed by Dee Rector", [11])
    ])
    func seriesAndPerson(_ prompt: String, films: [Int]) async throws {
        stubSeries()

        let result = try await service(prompt)

        #expect(result.movies.map(\.id) == films)
        #expect(result.degradations == [.unresolvedPerson("Jim Bold")])
    }

    @Test("the films of a series take a date and a genre", arguments: [
        ("Jim Bold movies from the 90s", [11]), ("Jim Bold comedies", [11]),
        ("Jim Bold movies since 2000 with Ann Actor", [12])
    ])
    func seriesAndFilter(_ prompt: String, films: [Int]) async throws {
        stubSeries()

        let result = try await service(prompt)

        #expect(result.movies.map(\.id) == films)
        #expect(result.degradations == [.unresolvedPerson("Jim Bold")])
    }

    @Test("a person with no film in the series is reported, and the series is kept")
    func seriesWithoutPerson() async throws {
        stubSeries()
        dataSource.personMovieCast = [1: [99]]

        let result = try await service("Jim Bold movies with Ann Actor")

        #expect(result.movies.map(\.id) == [11, 12, 13])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

    @Test("a series that has only an obscure film of the name does not take the place of the titles")
    func obscureSeries() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 60, title: "Christmas", votes: 4000)]
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 8, name: "Christmas Collection")]
        dataSource.collectionMovies = [8: [NLSFixture.movie(id: 61, title: "The Christmas Boots", votes: 40)]]

        #expect(try await service("Christmas movies").movies.map(\.id) == [60])
    }

    // MARK: - Words in front

    @Test("\"new\" and \"best\" do not filter by themselves when they are in the title", arguments: [
        ("Top Gun movies", "Top Gun"), ("New Girl movies", "New Girl")
    ])
    func wordInTitle(_ prompt: String, title: String) async throws {
        dataSource.searchMoviesHandler = { query in
            query == title ? [NLSFixture.movie(id: 60, title: title, year: 1986, votes: 900, rating: 6)] : []
        }

        let result = try await service(prompt)

        #expect(result.movies.map(\.id) == [60])
        #expect(result.degradations.contains(.relaxedConstraints) == false)
    }

    @Test("a nationality in front of one name is its own part when nothing has both for a name")
    func nationalityAndStudio() async throws {
        stub(companies: [NLSFixture.company(id: 213, name: "Nettix")])

        _ = try await service("Korean Nettix movies")

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == [213])
        #expect(filter.originalLanguage == "ko")
    }

    // MARK: - Like a title

    @Test("films like a title are found among a person's, by the genres they share")
    func similarAndPerson() async throws {
        dataSource.searchAllResult = ([NLSFixture.movie(id: 50, title: "Heat", votes: 7000)], [], [])
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 50, title: "Heat", votes: 7000)]
        dataSource.traitsResult = TitleTraits(genreIDs: [27, 35], keywordIDs: [])
        dataSource.discoverMoviesResult = [
            NLSFixture.movie(id: 50, title: "Heat", genreIDs: [27, 35]), NLSFixture.movie(id: 12, genreIDs: [35]),
            NLSFixture.movie(id: 11, genreIDs: [27, 35])
        ]

        let result = try await service("movies like Heat with Ann Actor")

        #expect(result.movies.map(\.id) == [11, 12])
        #expect(result.degradations == [.similarityApproximated])
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.withCast == [1] || filter.people == [1])
        #expect(filter.genresJoin == .or)
        #expect(dataSource.recommendedMoviesIDs.isEmpty)
    }

    @Test("a runtime narrows what TMDb recommends for a title")
    func similarAndRuntime() async throws {
        dataSource.searchAllResult = ([NLSFixture.movie(id: 50, title: "Heat", votes: 7000)], [], [])
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 50, title: "Heat", votes: 7000)]
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 11), NLSFixture.movie(id: 12)]
        dataSource.movieRuntimes = [11: .seconds(60 * 150), 12: .seconds(60 * 95)]

        let result = try await service("movies like Heat under 2 hours")

        #expect(result.movies.map(\.id) == [12])
        #expect(result.degradations.isEmpty)
    }

}
