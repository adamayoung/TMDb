//
//  SearchPlanExecutorGenreFilterTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// A genre beside a person, a title or a list word: "Tom Hanks comedies", "comedies
/// like Superbad", "upcoming horror movies".
///
@Suite("Genres as a filter")
struct SearchPlanExecutorGenreFilterTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(dataSource: dataSource) { NLSFixture.date(year: 2026) }
    }

    // MARK: - Similar titles

    @Test("similar movies keep only those of the genre")
    func similarMovies() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Superbad", votes: 100)]
        dataSource.recommendedMoviesPages = [
            1: [NLSFixture.movie(id: 2, genreIDs: [35, 18]), NLSFixture.movie(id: 3, genreIDs: [18])],
            2: [NLSFixture.movie(id: 4, genreIDs: [35])]
        ]

        let result = try await executor.execute(SearchPlan(
            intent: .similar, mediaType: .movie, title: "Superbad", genres: ["Comedy"]
        ))

        #expect(result.movies.map(\.id) == [2, 4])
        #expect(result.degradations.isEmpty)
    }

    @Test("similar series keep only those of the genre, by its TV name")
    func similarSeries() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1, name: "Dark", votes: 100)]
        dataSource.recommendedTVSeriesResult = [
            NLSFixture.tvSeries(id: 2, genreIDs: [10765]), NLSFixture.tvSeries(id: 3, genreIDs: [18])
        ]

        let result = try await executor.execute(SearchPlan(
            intent: .similar, mediaType: .tv, title: "Dark", genres: ["Science Fiction"]
        ))

        #expect(result.tvSeries.map(\.id) == [2])
    }

    @Test("a genre none of the similar titles has is dropped and reported")
    func similarWithoutGenre() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Heat", votes: 100)]
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 2, genreIDs: [80])]

        let result = try await executor.execute(SearchPlan(
            intent: .similar, mediaType: .movie, title: "Heat", genres: ["Music"]
        ))

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations == [.relaxedConstraints])
    }

    @Test("a mood and a minimum rating narrow the similar titles too")
    func similarMoodAndRating() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Heat", votes: 100)]
        dataSource.recommendedMoviesResult = [
            NLSFixture.movie(id: 2, genreIDs: [35], votes: 300, rating: 6),
            NLSFixture.movie(id: 3, genreIDs: [35], votes: 300, rating: 8),
            NLSFixture.movie(id: 4, genreIDs: [18], votes: 300, rating: 8)
        ]

        let result = try await executor.execute(SearchPlan(
            intent: .similar, mediaType: .movie, title: "Heat", moodTerm: "funny", minRating: 7
        ))

        #expect(result.movies.map(\.id) == [3])
        #expect(result.degradations == [.moodApproximated("funny")])
    }

    // MARK: - People

    @Test("a person's series keep only those of the genre")
    func personSeries() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 1, name: "Tina Fey", popularity: 5)]
        dataSource.personTVCreditsResult = [
            NLSFixture.tvSeries(id: 2, genreIDs: [35]), NLSFixture.tvSeries(id: 3, genreIDs: [18])
        ]

        let result = try await executor.execute(SearchPlan(
            intent: .byPerson, mediaType: .tv, people: ["Tina Fey"], genres: ["Comedy"]
        ))

        #expect(result.tvSeries.map(\.id) == [2])
        #expect(result.degradations.isEmpty)
    }

    @Test("beside a genre, a word that finds only somebody obscure is not a name")
    func obscureName() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 1, name: "Low Budgetson", popularity: 0.1)]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 2)]

        let result = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["low budget"], genres: ["Horror"]
        ), prompt: "low budget horror movies")

        #expect(result.movies.map(\.id) == [2])
        #expect(dataSource.lastMovieFilter?.withCast == nil)
        #expect(dataSource.lastMovieFilter?.genres == [27])
        #expect(result.degradations == [.unresolvedPerson("low budget")])
    }

    @Test("the name in \"comedies with X\" is a person's, whatever title has it")
    func nameAfterGenre() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 1, name: "Lucy Liu", popularity: 5)]
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 9, title: "Lucy", votes: 17000)]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 2)]

        let result = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Lucy"], genres: ["Comedy"]
        ), prompt: "comedies with Lucy")

        #expect(result.movies.map(\.id) == [2])
        #expect(dataSource.lastMovieFilter?.withCast == [1])
    }

    @Test("beside a genre, a TV prompt whose name is nobody's gives the genre")
    func obscureNameOfSeries() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 1, name: "Low Budgetson", popularity: 0.1)]
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 2)]

        let result = try await executor.execute(SearchPlan(
            intent: .byPerson, mediaType: .tv, people: ["low budget"], genres: ["Comedy"]
        ), prompt: "low budget comedy shows")

        #expect(result.tvSeries.map(\.id) == [2])
        #expect(dataSource.lastTVFilter?.genres == [35])
        #expect(result.degradations == [.unresolvedPerson("low budget")])
    }

    @Test("a job beside a genre says that the name is a person's, however little known")
    func obscureDirector() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 1, name: "Lucio Fulci", popularity: 0.5)]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 2)]

        _ = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Fulci"], crewRole: "Director", genres: ["Horror"]
        ), prompt: "horror movies directed by Fulci")

        #expect(dataSource.lastMovieFilter?.withCrew == [1])
    }

    @Test("the maker in \"animated movies by X\" can be a studio")
    func studioAfterGenre() async throws {
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 7, name: "Studio Ghibli")]
        dataSource.discoverMoviesResult = (1 ... 5).map { NLSFixture.movie(id: $0, votes: 9000) }

        _ = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Studio Ghibli"], crewRole: "Director", genres: ["Animation"]
        ), prompt: "animated movies by Studio Ghibli")

        #expect(dataSource.lastMovieFilter?.companies == [7])
        #expect(dataSource.lastMovieFilter?.genres == [16])
    }

    @Test("a series of films does not take the place of a studio that is named as the maker")
    func studioNotCollectionAfterGenre() async throws {
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 7, name: "Hammer Film")]
        dataSource.discoverMoviesResult = (1 ... 5).map { NLSFixture.movie(id: $0, votes: 9000) }
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 5, name: "Hammer Collection")]
        dataSource.collectionMovies = [5: [NLSFixture.movie(id: 50, votes: 4000)]]

        _ = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Hammer"], crewRole: "Director", genres: ["Animation"]
        ), prompt: "animated movies by Hammer")

        #expect(dataSource.lastMovieFilter?.companies == [7])
    }

    // MARK: - Genres of a mood

    @Test("the genres a mood stands for are dropped before the genre that was asked for")
    func moodGenresFirst() {
        let ladder = SearchPlanExecutor.relaxationLadder(.init(
            genreIDs: [99, 18, 10751], moodGenreIDs: [18, 10751], minRating: 7
        ))

        #expect(ladder.map(\.genreIDs) == [[99, 18, 10751], [99], [99], [], []])
    }

    @Test("similar titles without the genres of a mood still need the one that was asked for")
    func similarMoodGenres() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Blackfish", votes: 100)]
        dataSource.recommendedMoviesResult = [
            NLSFixture.movie(id: 2, genreIDs: [99]), NLSFixture.movie(id: 3, genreIDs: [18])
        ]

        let result = try await executor.execute(SearchPlan(
            intent: .similar, title: "Blackfish", genres: ["Documentary"], moodTerm: "funny"
        ))

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations == [.moodApproximated("funny"), .relaxedConstraints])
    }

    @Test("a mood does not ask for a rating of films that are not out yet")
    func upcomingMood() async throws {
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 2, year: 2027)]

        _ = try await executor.execute(SearchPlan(intent: .mood, moodTerm: "feel good", list: .upcoming))

        #expect(dataSource.lastMovieFilter?.voteAverageMin == nil)
    }

    // MARK: - List words

    @Test("\"upcoming\" beside a genre asks for films that are not out yet")
    func upcoming() async throws {
        dataSource.discoverMoviesResult = [
            NLSFixture.movie(id: 1, year: 2025), NLSFixture.movie(id: 2, year: 2027)
        ]

        let result = try await executor.execute(SearchPlan(intent: .browse, genres: ["Horror"], list: .upcoming))

        #expect(result.movies.map(\.id) == [2])
    }

    // MARK: - Genre names

    @Test("the words people use for a genre resolve as well", arguments: [
        ("comedies", [35]), ("animated", [16]), ("Documentaries", [99]), ("romantic comedies", [10749, 35]),
        ("rom-com", [10749, 35])
    ])
    func genreWords(_ name: String, ids: [Genre.ID]) async throws {
        var degradations: [SearchDegradation] = []

        let resolved = try await executor.resolveGenres([name], mediaType: nil, into: &degradations)

        #expect(resolved == ids)
        #expect(degradations.isEmpty)
    }

}
