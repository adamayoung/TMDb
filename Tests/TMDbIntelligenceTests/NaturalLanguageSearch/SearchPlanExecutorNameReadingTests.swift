//
//  SearchPlanExecutorNameReadingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Whether the name in "X movies" is a person, a title or a studio.
///
/// Popularity and vote counts are the live ones of 2026-12-25, so a change that
/// moves a boundary fails with the name it moved.
///
@Suite("SearchPlanExecutor name reading")
struct SearchPlanExecutorNameReadingTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1)]
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99, title: "Popular")]
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    private func stub(person name: String, popularity: Double, for query: String) {
        dataSource.searchPeopleHandler = {
            $0 == query ? [NLSFixture.person(id: 7, name: name, knownFor: "Acting", popularity: popularity)] : []
        }
    }

    private func stub(movie title: String, votes: Int, for query: String) {
        dataSource.searchMoviesHandler = {
            $0 == query ? [NLSFixture.movie(id: 50, title: title, year: 1976, votes: votes)] : []
        }
    }

    // MARK: - Person or title

    @Test("a well-known title beats a person nobody means", arguments: [
        ("Rocky", "Rocky Carroll", 1.5, "Rocky", 9277),
        ("Harry Potter", "Harry Potter", 0.04, "Harry Potter and the Philosopher's Stone", 30913),
        ("Star Wars", "Ghyslain Raza", 0.1, "Star Wars", 23412),
        ("Batman", "batman", 0.03, "The Batman", 13151),
        ("Oppenheimer", "Alan Oppenheimer", 3.2, "Oppenheimer", 13242),
        ("Scarface", "Scarface", 0.3, "Scarface", 13857),
        ("Lucy", "Lucy Liu", 5.9, "Lucy", 17710),
        ("Christmas", "Eric Christmas", 1.2, "A Christmas Carol", 5122)
    ])
    func titleWins(_ name: String, person: String, popularity: Double, title: String, votes: Int) async throws {
        stub(person: person, popularity: popularity, for: name)
        stub(movie: title, votes: votes, for: name)

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(result.movies.map(\.title) == [title])
        #expect(result.degradations.isEmpty)
        #expect(dataSource.discoverMoviesCallCount == 0)
    }

    @Test("a well-known person beats a title of their name", arguments: [
        ("Cher", "Cher", 1.6, "Cher: The Farewell Tour", 10),
        ("Denzel", "Denzel Washington", 6.9, "Denzel Washington: A Model American", 11),
        ("Hitchcock", "Alfred Hitchcock", 3.5, "Hitchcock", 1703),
        ("Prince", "Prince", 1.0, "Prince of Persia: The Sands of Time", 7504),
        ("Sting", "Sting", 2.3, "The Sting", 3243),
        ("Tom Hanks", "Tom Hanks", 10.8, "Tom Hanks: The Nomad", 13)
    ])
    func personWins(_ name: String, person: String, popularity: Double, title: String, votes: Int) async throws {
        stub(person: person, popularity: popularity, for: name)
        stub(movie: title, votes: votes, for: name)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("a title that only mentions the name does not count")
    func unrelatedTitle() async throws {
        stub(person: "Quentin Tarantino", popularity: 7.9, for: "Tarantino")
        stub(movie: "Django Unchained by Tarantino", votes: 28000, for: "Tarantino")

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tarantino"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("the title is looked up in the original language too")
    func originalTitle() async throws {
        stub(person: "Amélie Hoeferle", popularity: 2.8, for: "Intouchables")
        dataSource.searchMoviesHandler = { _ in
            [NLSFixture.movie(id: 50, title: "The Untouchables of Paris", originalTitle: "Intouchables", votes: 19253)]
        }

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Intouchables"]))

        #expect(result.movies.map(\.id) == [50])
    }

    @Test("fewer votes are needed for a series, which gets fewer")
    func seriesWins() async throws {
        stub(person: "Debra Monk", popularity: 3.3, for: "Monk")
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 60, name: "Monk", votes: 1376)]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Monk"]))

        #expect(result.tvSeries.map(\.id) == [60])
        #expect(dataSource.personTVCreditsIDs.isEmpty)
    }

    @Test("a person's series are still found when no title has the name")
    func personsSeries() async throws {
        stub(person: "Pedro Pascal", popularity: 20, for: "Pedro Pascal")

        _ = try await executor.execute(SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Pedro Pascal"]))

        #expect(dataSource.personTVCreditsIDs == [7])
    }

    @Test("a name written without capitals finds the same person")
    func lowercase() async throws {
        stub(person: "Tom Hanks", popularity: 10.8, for: "tom hanks")

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["tom hanks"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("a prompt that says somebody is in the films means a person", arguments: [
        "movies starring Lucy", "films with Lucy", "popular movies with Lucy", "what has Lucy been in"
    ])
    func personLead(_ prompt: String) async throws {
        stub(person: "Lucy Liu", popularity: 5.9, for: "Lucy")
        stub(movie: "Lucy", votes: 17710, for: "Lucy")
        let plan = SearchPlan(intent: .byPerson, people: ["Lucy"])

        _ = try await executor.execute(plan, prompt: prompt)

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("a prompt that does not say so leaves the name open")
    func noPersonLead() async throws {
        stub(person: "Lucy Liu", popularity: 5.9, for: "Lucy")
        stub(movie: "Lucy", votes: 17710, for: "Lucy")
        let plan = SearchPlan(intent: .byPerson, people: ["Lucy"])

        let result = try await executor.execute(plan, prompt: "Lucy movies")

        #expect(result.movies.map(\.title) == ["Lucy"])
    }

    // MARK: - Around the name

    @Test("words that ask for the films are dropped before a title too")
    func requestWords() async throws {
        stub(person: "batman", popularity: 0.03, for: "Batman")
        stub(movie: "Batman", votes: 9053, for: "Batman")

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Best Batman"]))

        #expect(result.movies.map(\.title) == ["Batman"])
    }

    @Test("a title with \"and\" in it is not two people")
    func titleWithAnd() async throws {
        dataSource.searchPeopleHandler = { name in
            name.contains(" ") ? [] : [NLSFixture.person(id: 8, name: name, popularity: 2)]
        }
        stub(movie: "Beauty and the Beast", votes: 16403, for: "Beauty and the Beast")

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Beauty and the Beast"]))

        #expect(result.movies.map(\.title) == ["Beauty and the Beast"])
    }

    @Test("a name with a job is a person, whatever else has it")
    func crewRole() async throws {
        stub(person: "Alan Oppenheimer", popularity: 3.2, for: "Oppenheimer")
        stub(movie: "Oppenheimer", votes: 13242, for: "Oppenheimer")

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Oppenheimer"], crewRole: "Director"))

        #expect(dataSource.lastMovieFilter?.withCrew == [7])
    }

    @Test("a name beside another person's is a person")
    func severalNames() async throws {
        dataSource.searchPeopleHandler = {
            $0 == "Rocky" ? [NLSFixture.person(id: 8, name: "Rocky Carroll", popularity: 1.5)] :
                [NLSFixture.person(id: 31, name: $0, popularity: 10.8)]
        }
        stub(movie: "Rocky", votes: 9277, for: "Rocky")

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tom Hanks", "Rocky"]))

        #expect(dataSource.lastMovieFilter?.withCast == [31, 8])
    }

    // MARK: - Filters on titles

    private func stubDunes() {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 1, title: "Dune", genreIDs: [878, 12], year: 2021, votes: 16453, rating: 7.8),
            NLSFixture.movie(id: 2, title: "Dune", genreIDs: [28, 878], year: 1984, votes: 3696, rating: 6.2)
        ]
    }

    @Test("a date picks among the titles")
    func dateOnTitles() async throws {
        stubDunes()

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Dune"], date: .exactYear(1984))
        )

        #expect(result.movies.map(\.id) == [2])
        #expect(!result.degradations.contains(.relaxedConstraints))
    }

    @Test("a minimum rating picks among the titles")
    func ratingOnTitles() async throws {
        stubDunes()

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Dune"], minRating: 7))

        #expect(result.movies.map(\.id) == [1])
    }

    @Test("a filter that leaves no title is dropped, and says so")
    func filterRelaxed() async throws {
        stubDunes()

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Dune"], date: .decade(1950))
        )

        #expect(result.movies.map(\.id) == [1, 2])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

    @Test("a filter that leaves no title does not drop the ones before it")
    func filtersRelaxedSeparately() async throws {
        stubDunes()

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Dune"], date: .decade(1980), minRating: 7)
        )

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

    @Test("a genre picks among the titles")
    func genreOnTitles() async throws {
        stubDunes()

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Dune"], genres: ["Action"])
        )

        #expect(result.movies.map(\.id) == [2])
        #expect(!result.degradations.contains(.relaxedConstraints))
    }

    @Test("a company or mood, which a title search cannot apply, is reported as dropped", arguments: [
        SearchPlan(intent: .byPerson, people: ["Dune"], companies: ["Sony"]),
        SearchPlan(intent: .byPerson, people: ["Dune"], moodTerm: "scary")
    ])
    func companyOrMoodOnTitles(_ plan: SearchPlan) async throws {
        stubDunes()

        let result = try await executor.execute(plan)

        #expect(result.movies.map(\.id) == [1, 2])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

    @Test("a runtime, which a title search cannot apply, is reported as dropped")
    func runtimeOnTitles() async throws {
        stubDunes()

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Dune"], runtimeMaxMinutes: 120)
        )

        #expect(result.movies.map(\.id) == [1, 2])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

}
