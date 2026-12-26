//
//  NaturalLanguagePlannerIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Real prompts driven through the rule-based planner and the live TMDb API.
///
/// Name recognition is left out, so names are recovered from the prompt's
/// structure and the suite runs on every platform, Linux included.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguagePlannerIntegrationTests {

    private struct NoNames: PersonNameExtracting {
        func people(in _: String) -> [String] {
            []
        }
    }

    private struct AlwaysEnglish: PromptLanguageDetecting {
        func isConfidentlyNonEnglish(_: String) -> Bool {
            false
        }
    }

    let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: NoNames(),
        languageDetector: AlwaysEnglish()
    )

    let executor: SearchPlanExecutor

    init() {
        let client = CredentialHelper.shared.makeClient()
        self.executor = SearchPlanExecutor(dataSource: LiveNaturalLanguageSearchDataSource(
            discover: client.discover,
            search: client.search,
            genres: client.genres,
            movies: client.movies,
            tvSeries: client.tvSeries,
            people: client.people,
            trending: client.trending,
            collections: client.collections
        ))
    }

    func search(_ prompt: String) async throws -> NaturalLanguageSearchResult {
        let plan = try #require(planner.confidentPlan(for: prompt))
        return try await executor.execute(plan, prompt: prompt)
    }

    @Test("a title question finds the right people", arguments: [
        ("cast of Once Upon a Time in Hollywood", "Leonardo DiCaprio"),
        ("cast of The Man from U.N.C.L.E.", "Henry Cavill"),
        ("Who’s in The Matrix?", "Keanu Reeves"),
        ("cast of Mamma Mia!", "Meryl Streep"),
        ("cast of The Truman Show", "Jim Carrey"),
        ("who directed Blade Runner 2049", "Denis Villeneuve"),
        ("who directed Dune 2021", "Denis Villeneuve"),
        ("who directed Dune 1984", "David Lynch"),
        ("cast of E.T.", "Drew Barrymore"),
        ("cast of Birdman", "Michael Keaton"),
        ("cast of Godfather", "Al Pacino"),
        ("cast of Leon", "Jean Reno"),
        ("cast of Shogun", "Hiroyuki Sanada"),
        ("who directed Wall-E", "Andrew Stanton"),
        ("cast of A.I.", "Haley Joel Osment"),
        ("cast of It", "Bill Skarsgård"),
        ("cast of the show It", "Tim Curry"),
        ("cast of Rocky 2", "Carl Weathers"),
        ("cast of Evil Dead 2", "Bruce Campbell"),
        ("cast of Die Hard II", "Bonnie Bedelia"),
        ("cast of Halloween 2", "Jamie Lee Curtis"),
        ("cast of Rocky 5", "Tommy Morrison"),
        ("cast of Alien 3", "Charles S. Dutton"),
        ("cast of Ocean's 11", "George Clooney"),
        ("cast of Toy Story Two", "Joan Cusack"),
        ("cast of Halloween Two", "Jamie Lee Curtis"),
        ("cast of Halloween Three", "Tom Atkins"),
        ("cast of Fifty First Dates", "Drew Barrymore"),
        ("cast of The Forty-Year-Old Virgin", "Steve Carell"),
        ("cast of 7 Samurai", "Toshirō Mifune"),
        ("cast of Twelve Angry Men", "Henry Fonda"),
        ("cast of Fast Five", "Dwayne Johnson"),
        ("cast of Twelve Monkeys", "Bruce Willis"),
        ("cast of The Ten Commandments", "Charlton Heston"),
        ("cast of One Flew Over the Cuckoo's Nest", "Jack Nicholson"),
        ("cast of Mad Max", "Mel Gibson"),
        ("cast of I, Robot", "Will Smith"),
        ("cast of X-Men", "Patrick Stewart"),
        ("cast of V for Vendetta", "Natalie Portman"),
        ("cast of Malcolm X", "Denzel Washington"),
        ("cast of Bee Movie", "Jerry Seinfeld"),
        ("who directed Bee Movie", "Simon J. Smith"),
        ("cast of The LEGO Movie", "Chris Pratt"),
        ("cast of Scary Movie", "Anna Faris"),
        ("cast of the movie Jaws", "Roy Scheider"),
        ("cast of the movie Fargo", "Frances McDormand"),
        ("cast of The Office", "Steve Carell"),
        ("who directed Breaking Bad", "Vince Gilligan"),
        ("who wrote Fleabag", "Phoebe Waller-Bridge"),
        ("who directed Dune in 1984", "David Lynch"),
        ("cast of Ghostbusters (2016)", "Kristen Wiig"),
        ("cast of La vita è bella", "Roberto Benigni"),
        ("who is in the cast of Friends", "Jennifer Aniston"),
        ("cast of Law and Order", "Jerry Orbach"),
        ("show me the cast of Dune", "Timothée Chalamet"),
        ("who is the director of photography of The Revenant", "Emmanuel Lubezki")
    ])
    func titleQuestion(_ prompt: String, person: String) async throws {
        let result = try await search(prompt)

        #expect(result.people.contains { $0.name == person })
    }

    @Test("a title ending in a year has recommendations")
    func similarToTitleWithYear() async throws {
        let result = try await search("movies like Blade Runner 2049")

        #expect(!result.movies.isEmpty)
    }

    @Test("a title ending in Movie finds that movie")
    func movieTitle() async throws {
        let result = try await search("Bee Movie")

        #expect(result.movies.contains { $0.title == "Bee Movie" })
    }

    @Test("movies by a director include films they are not in")
    func moviesByDirector() async throws {
        let result = try await search("movies by Steven Spielberg")

        #expect(result.movies.contains { $0.title == "Schindler's List" })
    }

    @Test("a popular list with a decade stays within it")
    func popularFromDecade() async throws {
        let result = try await search("popular movies from the 90s")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        #expect(!result.movies.isEmpty)
        for movie in result.movies {
            let releaseDate = try #require(movie.releaseDate)
            #expect((1990 ... 1999).contains(calendar.component(.year, from: releaseDate)))
        }
    }

    @Test("a date with one end open, or two dates, is a range of years", arguments: [
        ("popular movies before 1980", 1874 ... 1979),
        ("top rated movies from 2010 to 2015", 2010 ... 2015),
        ("popular movies from the late 90s", 1997 ... 1999),
        ("popular movies in the eighties", 1980 ... 1989),
        ("Tom Hanks movies from 1994 to 1999", 1994 ... 1999)
    ])
    func yearRange(_ prompt: String, years: ClosedRange<Int>) async throws {
        let result = try await search(prompt)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let released = try result.movies.map { try calendar.component(.year, from: #require($0.releaseDate)) }
        #expect(released.count > 1)
        #expect(released.allSatisfy(years.contains))
        // More than one year, which a date read as a single year would not give.
        #expect(Set(released).count > 1)
    }

    @Test("last year is the previous calendar year only", arguments: [
        "popular movies from last year", "last year's top rated movies"
    ])
    func lastYear(_ prompt: String) async throws {
        let result = try await search(prompt)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let released = try result.movies.map { try calendar.component(.year, from: #require($0.releaseDate)) }
        #expect(Set(released) == [Calendar(identifier: .gregorian).component(.year, from: .now) - 1])
    }

    @Test("this year is the current calendar year only", arguments: [
        "this year's popular movies", "Tom Hanks movies this year"
    ])
    func thisYear(_ prompt: String) async throws {
        let result = try await search(prompt)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let released = try result.movies.map { try calendar.component(.year, from: #require($0.releaseDate)) }
        // Early in a year a person may have no film in it, and any of theirs are given instead.
        if !result.degradations.contains(.relaxedConstraints) {
            #expect(Set(released) == [Calendar(identifier: .gregorian).component(.year, from: .now)])
        }
        #expect(!result.movies.isEmpty)
    }

    @Test("a title that opens with last year finds that film")
    func lastYearInTitle() async throws {
        let result = try await search("Last Year at Marienbad")

        #expect(result.movies.first?.title == "Last Year at Marienbad")
    }

    @Test("a person's films since a year include later years")
    func sinceYear() async throws {
        let result = try await search("Tom Hanks movies since 2015")

        #expect(result.movies.contains { $0.title == "Sully" })
        #expect(!result.movies.contains { $0.title == "Forrest Gump" })
    }

    @Test("a popular list of people is not the trending list")
    func popularPeople() async throws {
        let result = try await search("popular actors")

        #expect(!result.people.isEmpty)
    }

    @Test("a person's films are the ones they are known for", arguments: [
        ("Christopher Nolan movies", "Inception"),
        ("Hans Zimmer movies", "Interstellar"),
        ("Tom Hanks movies", "Forrest Gump"),
        ("movies directed by Steve McQueen", "12 Years a Slave"),
        ("movies with Tom Hanks and Meg Ryan", "Sleepless in Seattle"),
        ("Show me Tom Hanks movies", "Forrest Gump"),
        ("Best Tom Hanks movies", "Forrest Gump"),
        ("Good Will Hunting movies", "Good Will Hunting"),
        ("Get Out movies", "Get Out"),
        ("Mission Impossible movies", "Mission: Impossible")
    ])
    func filmsByPerson(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
    }

    @Test("a writer's TV series are the ones they made")
    func seriesByWriter() async throws {
        let result = try await search("Vince Gilligan shows")

        #expect(result.tvSeries.first?.name == "Better Call Saul" || result.tvSeries.first?.name == "Breaking Bad")
        #expect(result.tvSeries.contains { $0.name == "Breaking Bad" })
    }

    @Test("a list word with a person gives that person's films", arguments: [
        ("popular movies with Tom Hanks", "Forrest Gump"),
        ("popular movies with tom hanks", "Forrest Gump"),
        ("highly rated Tom Hanks movies", "Forrest Gump"),
        ("movies starring Tom Hanks which are highly rated", "Forrest Gump"),
        ("popular movies with Doris Day", "Pillow Talk"),
        ("popular Mission Impossible movies", "Mission: Impossible")
    ])
    func listWordWithPerson(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
        #expect(!result.degradations.contains(.relaxedConstraints))
        #expect(!result.degradations.contains(.underspecified))
    }

    @Test("a rating word leaves out a person's films below the floor")
    func ratedFilmsByPerson() async throws {
        let result = try await search("highly rated Tom Hanks movies")

        #expect(result.movies.allSatisfy { ($0.voteAverage ?? 0) >= 7 })
    }

    @Test("a word that no name is gives the list")
    func listWordWithoutName() async throws {
        #expect(try await search("popular movies by genre").movies.count == 20)
    }

    @Test("a word that is not a name is reported, and gives the list")
    func listWordWithoutPerson() async throws {
        let result = try await search("popular movies with subtitles")

        #expect(result.movies.count == 20)
        #expect(result.degradations.contains(.underspecified))
    }

    @Test("a title that contains a list word finds that title", arguments: [
        ("Popular Mechanics for Kids", "Popular Mechanics for Kids"),
        ("Popular Mechanics", "Popular Mechanics for Kids"),
        ("Trending Topics", "Trending Topics")
    ])
    func titleWithListWord(_ prompt: String, series: String) async throws {
        let result = try await search(prompt)

        #expect(result.tvSeries.contains { $0.name == series })
    }

    @Test("upcoming TV series have not started")
    func upcomingTVSeries() async throws {
        let result = try await search("upcoming tv shows")

        // A day's leeway, because a series can start while its date is read in
        // another time zone.
        let yesterday = Date().addingTimeInterval(-24 * 60 * 60)
        #expect(!result.tvSeries.isEmpty)
        #expect(result.tvSeries.compactMap(\.firstAirDate).allSatisfy { $0 > yesterday })
    }

    @Test("a weekly trending list returns results", arguments: [
        "trending movies this week", "trending tv shows this week", "trending people this week"
    ])
    func weeklyTrending(_ prompt: String) async throws {
        let result = try await search(prompt)

        #expect(!result.movies.isEmpty || !result.tvSeries.isEmpty || !result.people.isEmpty)
    }

}

// MARK: - Sequels

extension NaturalLanguagePlannerIntegrationTests {

    @Test("a sequel is found by its number when its own title has none, or another kind", arguments: [
        ("cast of Halloween 3", "Tom Atkins"),
        ("cast of Avatar 3", "Oona Chaplin"),
        ("cast of Thor 3", "Cate Blanchett"),
        ("cast of Shrek 3", "Justin Timberlake"),
        ("cast of Avengers 3", "Peter Dinklage"),
        ("cast of Matrix 2", "Lambert Wilson"),
        ("cast of X-Men 2", "Brian Cox")
    ])
    func numberedSequel(_ prompt: String, person: String) async throws {
        let result = try await search(prompt)

        #expect(result.people.contains { $0.name == person })
    }

    @Test("a sequel typed with the other kind of numeral is not taken for a related film", arguments: [
        ("cast of Rocky 2", "Michael B. Jordan"),
        ("cast of Evil Dead 2", "Embeth Davidtz"),
        ("cast of Die Hard II", "Jeremy Irons")
    ])
    func sequelIsNotRelatedFilm(_ prompt: String, person: String) async throws {
        let result = try await search(prompt)

        #expect(!result.people.isEmpty)
        #expect(!result.people.contains { $0.name == person })
    }

}

extension NaturalLanguagePlannerIntegrationTests {

    @Test("the years around this one leave it out", arguments: [
        ("Tom Hanks movies before this year", nil, -1, []),
        ("popular movies before last year", nil, -2, []),
        ("popular movies no older than last year", -1, 0, []),
        ("popular movies after this year", 1, nil, []),
        ("best horror movies after this year", 1, nil, [.relaxedConstraints]),
        ("movies like Dune after this year", 1, nil, [.similarityApproximated])
    ] as [(String, Int?, Int?, [SearchDegradation])])
    func aroundThisYear(
        _ prompt: String,
        first: Int?,
        last: Int?,
        degradations: [SearchDegradation]
    ) async throws {
        let result = try await search(prompt)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let thisYear = Calendar(identifier: .gregorian).component(.year, from: .now)
        let released = try result.movies.map {
            try calendar.component(.year, from: #require($0.releaseDate)) - thisYear
        }
        #expect(released.count > 1)
        #expect(released.allSatisfy { $0 >= first ?? .min && $0 <= last ?? .max })
        #expect(result.degradations == degradations)
    }

}
