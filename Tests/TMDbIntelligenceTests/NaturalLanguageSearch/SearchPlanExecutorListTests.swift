//
//  SearchPlanExecutorListTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanExecutor lists")
struct SearchPlanExecutorListTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    /// 11:00 GMT on 1 June 2026, which is 1 June in every time zone CI runs in.
    /// `NLSFixture` dates every title 1 June of its year.
    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(
            dataSource: dataSource,
            now: { NLSFixture.date(year: 2026).addingTimeInterval(11 * 60 * 60) }
        )
    }

    // MARK: - Titles

    @Test("a title that contains a list word is found")
    func exactTitle() async throws {
        dataSource.searchAllResult = (
            [NLSFixture.movie(id: 1, title: "Popular Mechanics For Kids - Slither & Slime")],
            [NLSFixture.tvSeries(id: 14213, name: "Popular Mechanics for Kids")],
            []
        )

        let result = try await executor.execute(
            SearchPlan(intent: .list, title: "popular mechanics for kids", list: .popular)
        )

        #expect(result.tvSeries.map(\.id) == [14213])
        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations.isEmpty)
        #expect(dataSource.lastCuratedMovieKind == nil)
    }

    @Test("a title nobody has used gives the list, and says the words were not used")
    func unknownTitle() async throws {
        dataSource.searchAllResult = ([NLSFixture.movie(id: 1, title: "Trending Topics: The Movie")], [], [])
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 2)]

        let result = try await executor.execute(
            SearchPlan(intent: .list, title: "what's trending on netflix", list: .trending)
        )

        #expect(dataSource.lastCuratedMovieKind == .trending)
        #expect(result.movies.map(\.id) == [2])
        #expect(result.interpretation == nil)
        #expect(result.degradations == [.underspecified])
    }

    @Test("a plain list looks up no title")
    func plainList() async throws {
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 2)]

        let result = try await executor.execute(SearchPlan(intent: .list, list: .popular))

        #expect(dataSource.searchAllQueries.isEmpty)
        #expect(result.degradations.isEmpty)
    }

    // MARK: - Upcoming TV

    @Test("upcoming TV series are those that have not started")
    func upcomingTVSeries() async throws {
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1, year: 2027)]

        let result = try await executor.execute(SearchPlan(intent: .list, mediaType: .tv, list: .upcoming))

        let filter = try #require(dataSource.lastTVFilter)
        #expect(filter.firstAirDateMin == NLSFixture.date(year: 2026).addingTimeInterval(24 * 60 * 60))
        #expect(filter.firstAirDateMax == nil)
        #expect(result.tvSeries.map(\.id) == [1])
        #expect(dataSource.lastCuratedTVKind == nil)
    }

    @Test("upcoming TV series this year end with the year")
    func upcomingTVSeriesThisYear() async throws {
        _ = try await executor.execute(
            SearchPlan(intent: .list, mediaType: .tv, date: .thisYear, list: .upcoming)
        )

        #expect(dataSource.lastTVFilter?.firstAirDateMax == executor.endOfYear(2026))
    }

    @Test("upcoming movies are still TMDb's list")
    func upcomingMovies() async throws {
        _ = try await executor.execute(SearchPlan(intent: .list, mediaType: .movie, list: .upcoming))

        #expect(dataSource.lastCuratedMovieKind == .upcoming)
    }

    // MARK: - Trending

    @Test("trending people use the window asked for", arguments: [
        (SearchPlan.ListKind.trending, TrendingTimeWindowFilterType.day), (.trendingThisWeek, .week)
    ])
    func trendingPeopleWindow(_ kind: SearchPlan.ListKind, window: TrendingTimeWindowFilterType) async throws {
        _ = try await executor.execute(SearchPlan(intent: .list, mediaType: .person, list: kind))

        #expect(dataSource.lastTrendingPeopleWindow == window)
    }

    // MARK: - A person's films

    private func byPerson(_ list: SearchPlan.ListKind, minRating: Double? = nil) -> SearchPlan {
        SearchPlan(intent: .byPerson, people: ["Tom Hanks"], minRating: minRating, list: list)
    }

    @Test("popular and trending add no filter to a person's films", arguments: [
        SearchPlan.ListKind.popular, .trending, .trendingThisWeek
    ])
    func popularWithPerson(_ kind: SearchPlan.ListKind) async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 1994)]

        let result = try await executor.execute(byPerson(kind))

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter == DiscoverMovieFilter(includeAdult: false, withCast: [31]))
        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations.isEmpty)
    }

    @Test("a person's upcoming films are those not released yet")
    func upcomingWithPerson() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.discoverMoviesResult = [
            NLSFixture.movie(id: 1, year: 2026), NLSFixture.movie(id: 2, year: 2027), NLSFixture.movie(id: 3)
        ]

        let result = try await executor.execute(byPerson(.upcoming))

        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .from(2026))
        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations.isEmpty)
    }

    @Test("a person with nothing upcoming gets their films, and is told so")
    func nothingUpcoming() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 1994)]

        let result = try await executor.execute(byPerson(.upcoming))

        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == nil)
        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations == [.relaxedConstraints])
    }

    @Test("a person's films now playing are the recent ones")
    func nowPlayingWithPerson() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 2027), NLSFixture.movie(id: 2, year: 2026)]

        let result = try await executor.execute(byPerson(.nowPlaying))

        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .on(2026))
        #expect(result.movies.map(\.id) == [2])
    }

    @Test("an explicit date narrows the request, and the list word still applies")
    func upcomingWithDate() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 2026), NLSFixture.movie(id: 2, year: 2027)]

        let result = try await executor.execute(
            SearchPlan(
                intent: .byPerson,
                people: ["Tom Hanks"],
                date: .between(start: 2026, end: 2028),
                list: .upcoming
            )
        )

        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .between(start: 2026, end: 2028))
        #expect(result.movies.map(\.id) == [2])
    }

    @Test("an open-ended date does not stop at this year for upcoming films")
    func upcomingSinceYear() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1, year: 2027), NLSFixture.movie(id: 2, year: 2029)]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Tom Hanks"], date: .since(2028), list: .upcoming)
        )

        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .from(2028))
        #expect(result.movies.map(\.id) == [2])
    }

    @Test("a rating word beside a name nobody has still falls back to its list")
    func unknownPersonHighlyRated() async throws {
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 9)]

        let result = try await executor.execute(byPerson(.topRated, minRating: 7))

        #expect(dataSource.lastCuratedMovieKind == .topRated)
        #expect(dataSource.lastMovieFilter == nil)
        #expect(result.degradations == [.unresolvedPerson("Tom Hanks"), .underspecified])
    }

    @Test("an obscure person named in full is found behind a request word")
    func obscurePersonBehindRequestWord() async throws {
        dataSource.searchPeopleHandler = { $0 == "Jane Doe" ? [NLSFixture.person(id: 7, name: "Jane Doe")] : [] }
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["new Jane Doe"], list: .popular)
        )

        #expect(dataSource.lastMovieFilter?.withCast == [7])
        #expect(result.degradations.isEmpty)
    }

    @Test("a name nobody has falls back to the list asked for")
    func unknownPerson() async throws {
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 9)]

        let result = try await executor.execute(byPerson(.upcoming))

        #expect(dataSource.lastCuratedMovieKind == .upcoming)
        #expect(result.movies.map(\.id) == [9])
        #expect(result.degradations == [.unresolvedPerson("Tom Hanks"), .underspecified])
    }

    @Test("a word that only finds somebody obscure gives the list", arguments: [
        ("tom hanks", "Tom Hanks", 0.1, true), ("denzel", "Denzel Washington", 6.9, true),
        ("genre", "Arthur Genre", 0.2, false)
    ])
    func obscurePerson(_ name: String, found: String, popularity: Double, isPerson: Bool) async throws {
        dataSource.searchPeopleResult = [
            PersonListItem(id: 31, name: found, originalName: found, gender: .unknown, popularity: popularity)
        ]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 2, title: "Genre")]
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 3)]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: [name], list: .popular))

        #expect(result.movies.map(\.id) == (isPerson ? [1] : [3]))
        #expect(result.degradations == (isPerson ? [] : [.unresolvedPerson(name), .underspecified]))
    }

    @Test("a capitalised word that is nobody known is looked up as a title")
    func obscurePersonWithTitle() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Batman")]
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 268, title: "Batman")]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Batman"], list: .popular))

        #expect(result.movies.map(\.id) == [268])
        #expect(result.degradations == [.unresolvedPerson("Batman")])
    }

    @Test("a word that only appears inside titles gives the list")
    func obscurePersonWithinTitles() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "The Netflix Afterparty")]
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 9)]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Netflix"], list: .popular))

        #expect(result.movies.map(\.id) == [9])
        #expect(result.degradations == [.unresolvedPerson("Netflix"), .underspecified])
    }

    @Test("titles found for a name are narrowed as the list word asks")
    func upcomingTitles() async throws {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 268, title: "Batman", year: 1989), NLSFixture.movie(
                id: 2,
                title: "Batman 2",
                year: 2027
            )
        ]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Batman"], list: .upcoming))

        #expect(result.movies.map(\.id) == [2])
    }

}

@Suite("SearchPlanExecutor list words with a person's TV series")
struct SearchPlanExecutorListTVSeriesTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    /// 11:00 GMT on 1 June 2026, which is 1 June in every time zone CI runs in.
    private var executor: SearchPlanExecutor {
        SearchPlanExecutor(
            dataSource: dataSource,
            now: { NLSFixture.date(year: 2026).addingTimeInterval(11 * 60 * 60) }
        )
    }

    private func byPerson(_ list: SearchPlan.ListKind, minRating: Double? = nil) -> SearchPlan {
        SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Tom Hanks"], minRating: minRating, list: list)
    }

    private func rated(_ id: Int, _ voteAverage: Double?, year: Int = 2020) -> TVSeriesListItem {
        TVSeriesListItem(
            id: id, name: "Series \(id)", originalName: "Series \(id)", originalLanguage: "en", overview: "",
            genreIDs: [], firstAirDate: NLSFixture.date(year: year), originCountries: [],
            voteAverage: voteAverage, voteCount: 1000
        )
    }

    @Test("a rating floor applies to a person's TV series")
    func ratedTVSeries() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.personTVCreditsResult = [rated(1, 6.9), rated(2, 7), rated(3, nil)]

        let result = try await executor.execute(byPerson(.topRated, minRating: 7))

        #expect(result.tvSeries.map(\.id) == [2])
        #expect(result.degradations.isEmpty)
    }

    @Test("a rating floor none of a person's TV series reach is dropped, and the caller is told")
    func ratingFloorRelaxed() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.personTVCreditsResult = [rated(1, 6)]

        let result = try await executor.execute(byPerson(.topRated, minRating: 7))

        #expect(result.tvSeries.map(\.id) == [1])
        #expect(result.degradations == [.relaxedConstraints])
    }

    @Test("a person's TV series on now are those in TMDb's list, whenever they began", arguments: [
        SearchPlan.ListKind.nowPlaying, .airingToday
    ])
    func onNowTVSeriesWithPerson(_ kind: SearchPlan.ListKind) async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.personTVCreditsResult = [rated(1, 8, year: 2023), rated(2, 8, year: 2026)]
        dataSource.curatedTVSeriesResult = [rated(1, 8, year: 2023), rated(3, 8)]

        let result = try await executor.execute(byPerson(kind))

        #expect(dataSource.lastCuratedTVKind == kind)
        #expect(result.tvSeries.map(\.id) == [1])
        #expect(result.degradations.isEmpty)
    }

    @Test("the list a name nobody has falls back to keeps the date")
    func unknownPersonKeepsDate() async throws {
        let result = try await executor.execute(SearchPlan(
            intent: .byPerson, mediaType: .tv, people: ["Zzyzx Qqq"], date: .thisYear, list: .upcoming
        ))

        #expect(dataSource.lastTVFilter?.firstAirDateMax == executor.endOfYear(2026))
        #expect(result.degradations == [.unresolvedPerson("Zzyzx Qqq"), .underspecified])
    }

    @Test("a person with nothing on now gets their series, and the caller is told")
    func nothingOnNow() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.personTVCreditsResult = [rated(1, 8)]

        let result = try await executor.execute(byPerson(.airingToday))

        #expect(result.tvSeries.map(\.id) == [1])
        #expect(result.degradations == [.relaxedConstraints])
    }

    @Test("a person's upcoming TV series have not started")
    func upcomingTVSeriesWithPerson() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 31, name: "Tom Hanks")]
        dataSource.personTVCreditsResult = [rated(1, 8, year: 2020), rated(2, nil, year: 2027)]

        let result = try await executor.execute(byPerson(.upcoming))

        #expect(result.tvSeries.map(\.id) == [2])
    }

}
