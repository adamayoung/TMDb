//
//  SearchPlanExecutorByPersonTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Whose work a "by person" plan returns. Each case is a prompt that returned the
/// wrong films against the live API on 2026-12-25.
///
@Suite("SearchPlanExecutor by person")
struct SearchPlanExecutorByPersonTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    private static let people = [
        "Tom Hanks": [NLSFixture.person(id: 31, name: "Tom Hanks", knownFor: "Acting")],
        "Meg Ryan": [NLSFixture.person(id: 5344, name: "Meg Ryan", knownFor: "Acting")],
        "Christopher Nolan": [NLSFixture.person(id: 525, name: "Christopher Nolan", knownFor: "Directing")],
        "Hans Zimmer": [NLSFixture.person(id: 947, name: "Hans Zimmer", knownFor: "Sound")],
        "Cher": [NLSFixture.person(id: 38225, name: "Cher")],
        "Steve McQueen": [
            NLSFixture.person(id: 13565, name: "Steve McQueen", knownFor: "Acting"),
            NLSFixture.person(id: 2_710_789, name: "Steven R. McQueen", knownFor: "Directing"),
            NLSFixture.person(id: 72757, name: "Steve McQueen", knownFor: "Directing")
        ],
        "meg ryan": [NLSFixture.person(id: 5344, name: "Meg Ryan", knownFor: "Acting")],
        "dogs": [NLSFixture.person(id: 8, name: "Janina Dogs", knownFor: "Acting")],
        "Key and Peele": [NLSFixture.person(id: 7, name: "Key and Peele", knownFor: "Acting")]
    ]

    private func stubPeople() {
        dataSource.searchPeopleHandler = { Self.people[$0] ?? [] }
    }

    // MARK: - Cast or crew

    @Test("an actor's films are the ones they are in")
    func actorIsCast() async throws {
        stubPeople()

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tom Hanks"]))

        #expect(dataSource.lastMovieFilter?.withCast == [31])
        #expect(dataSource.lastMovieFilter?.withCrew == nil)
    }

    @Test("a film-maker's films are the ones they worked on, not their cameos", arguments: [
        ("Christopher Nolan", 525), ("Hans Zimmer", 947)
    ])
    func filmMakerIsCrew(_ name: String, id: Int) async throws {
        stubPeople()

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(dataSource.lastMovieFilter?.withCrew == [id])
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    @Test("a person TMDb gives no department is taken for an actor")
    func unknownDepartmentIsCast() async throws {
        stubPeople()

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Cher"]))

        #expect(dataSource.lastMovieFilter?.withCast == [38225])
    }

    @Test("an actor and a film-maker together are cast and crew")
    func actorAndFilmMaker() async throws {
        stubPeople()

        _ = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Tom Hanks", "Christopher Nolan"])
        )

        #expect(dataSource.lastMovieFilter?.withCast == [31])
        #expect(dataSource.lastMovieFilter?.withCrew == [525])
    }

    @Test("a crew role makes an actor crew")
    func crewRoleMakesCrew() async throws {
        stubPeople()

        _ = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Tom Hanks"], crewRole: "Director")
        )

        #expect(dataSource.lastMovieFilter?.withCrew == [31])
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    // MARK: - Namesakes

    @Test("of two people with one name, a crew role picks the one known for it")
    func namesakeForRole() async throws {
        stubPeople()

        _ = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Steve McQueen"], crewRole: "Director")
        )

        #expect(dataSource.lastMovieFilter?.withCrew == [72757])
    }

    @Test("with no crew role the first of two namesakes stands")
    func namesakeWithoutRole() async throws {
        stubPeople()

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Steve McQueen"]))

        #expect(dataSource.lastMovieFilter?.withCast == [13565])
    }

    @Test("a crew role nobody of that name is known for leaves the first match")
    func namesakeWithoutMatch() async throws {
        stubPeople()

        _ = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Steve McQueen"], crewRole: "Original Music Composer")
        )

        #expect(dataSource.lastMovieFilter?.withCrew == [13565])
    }

    // MARK: - Two names

    @Test("two names joined together are two people", arguments: [
        "Tom Hanks and Meg Ryan", "Tom Hanks & Meg Ryan", "Tom Hanks, Meg Ryan", "Tom Hanks, and Meg Ryan"
    ])
    func twoNames(_ names: String) async throws {
        stubPeople()

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: [names]))

        #expect(dataSource.lastMovieFilter?.withCast == [31, 5344])
        #expect(result.degradations.isEmpty)
    }

    /// TMDb's person search finds Janina Dogs for "dogs".
    @Test("a lowercase word beside a name is not a person who shares it")
    func subjectBesideName() async throws {
        stubPeople()

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tom Hanks and dogs"]))

        #expect(dataSource.lastMovieFilter?.withCast == [31])
        #expect(result.degradations == [.unresolvedPerson("dogs")])
    }

    /// TMDb's person search finds somebody for each of these.
    @Test("two lowercase words are only people when they are known", arguments: [
        ("vampires and werewolves", 0.2, nil), ("denzel and zendaya", 6.0, [7])
    ] as [(String, Double, [Int]?)])
    func lowercaseWords(_ names: String, popularity: Double, cast: [Int]?) async throws {
        dataSource.searchPeopleHandler = {
            $0 == names ? [] : [NLSFixture.person(id: 7, name: "Ann \($0)", popularity: popularity)]
        }

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: [names]))

        #expect(dataSource.lastMovieFilter?.withCast.map(Set.init) == cast.map(Set.init))
    }

    @Test("a whole name typed in lowercase beside another is a person")
    func lowercaseNameBesideName() async throws {
        stubPeople()

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tom Hanks and meg ryan"]))

        #expect(dataSource.lastMovieFilter?.withCast == [31, 5344])
    }

    @Test("a name that contains \"and\" is one person when TMDb knows it")
    func nameContainingAnd() async throws {
        stubPeople()

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Key and Peele"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
        #expect(dataSource.searchPeopleQueries == ["Key and Peele"])
    }

    @Test("of two names, the one TMDb does not know is reported and the other used")
    func oneOfTwoNamesUnknown() async throws {
        stubPeople()

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Tom Hanks and Nobody Atall"])
        )

        #expect(dataSource.lastMovieFilter?.withCast == [31])
        #expect(result.degradations == [.unresolvedPerson("Nobody Atall")])
    }

    // MARK: - Nobody of that name

    @Test("a name nobody has is searched for as a title")
    func unknownNameIsSearchedAsTitle() async throws {
        stubPeople()
        dataSource.searchMoviesHandler = { query in
            query == "Mission Impossible" ? [NLSFixture.movie(id: 954, title: "Mission: Impossible")] : []
        }
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99, title: "Popular")]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Mission Impossible"])
        )

        #expect(result.movies.map(\.id) == [954])
        #expect(result.degradations == [.unresolvedPerson("Mission Impossible")])
    }

    @Test("a name nobody has is searched for as a TV series when the plan asks for TV")
    func unknownNameIsSearchedAsTVSeries() async throws {
        stubPeople()
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad")]
        dataSource.curatedTVSeriesResult = [NLSFixture.tvSeries(id: 99, name: "Popular")]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Breaking Bad"])
        )

        #expect(result.tvSeries.map(\.id) == [1396])
        #expect(dataSource.searchTVSeriesQueries == ["Breaking Bad"])
        #expect(result.degradations == [.unresolvedPerson("Breaking Bad")])
    }

    @Test("a name that is nobody and nothing falls back to the popular list")
    func unknownNameAndTitle() async throws {
        stubPeople()
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99, title: "Popular")]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Zzyzx Qqq"]))

        #expect(result.movies.map(\.id) == [99])
        #expect(result.degradations == [.unresolvedPerson("Zzyzx Qqq"), .underspecified])
    }

    // MARK: - TV

    @Test("a writer's TV series are the ones they made, not the ones they appeared on")
    func writerTVSeriesAreCrew() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 66633, name: "Vince Gilligan", knownFor: "Writing")]
        dataSource.personTVCreditsResult = [NLSFixture.tvSeries(id: 1, name: "Talking Bad")]
        dataSource.personTVCrewCreditsResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad")]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Vince Gilligan"])
        )

        #expect(result.tvSeries.map(\.id) == [1396])
    }

    @Test("an actor's TV series are the ones they are in")
    func actorTVSeriesAreCast() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 17419, name: "Bryan Cranston", knownFor: "Acting")]
        dataSource.personTVCreditsResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad")]
        dataSource.personTVCrewCreditsResult = [NLSFixture.tvSeries(id: 2, name: "Sneaky Pete")]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Bryan Cranston"])
        )

        #expect(result.tvSeries.map(\.id) == [1396])
    }

    @Test("a crew role asks for the TV series an actor worked on")
    func actorTVSeriesWithCrewRole() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 17419, name: "Bryan Cranston", knownFor: "Acting")]
        dataSource.personTVCreditsResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad")]
        dataSource.personTVCrewCreditsResult = [NLSFixture.tvSeries(id: 2, name: "Sneaky Pete")]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Bryan Cranston"], crewRole: "Director")
        )

        #expect(result.tvSeries.map(\.id) == [2])
    }

    @Test("a writer with no crew credits on TV still has the series they were in")
    func writerWithoutCrewCredits() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 3027, name: "Stephen King", knownFor: "Writing")]
        dataSource.personTVCreditsResult = [NLSFixture.tvSeries(id: 5, name: "Kingdom Hospital")]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Stephen King"])
        )

        #expect(result.tvSeries.map(\.id) == [5])
    }

}
