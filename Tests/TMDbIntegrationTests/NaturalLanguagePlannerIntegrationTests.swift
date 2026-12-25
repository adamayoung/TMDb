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

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: NoNames(),
        languageDetector: AlwaysEnglish()
    )

    private let executor: SearchPlanExecutor

    init() {
        let client = CredentialHelper.shared.makeClient()
        self.executor = SearchPlanExecutor(dataSource: LiveNaturalLanguageSearchDataSource(
            discover: client.discover,
            search: client.search,
            genres: client.genres,
            movies: client.movies,
            tvSeries: client.tvSeries,
            people: client.people,
            trending: client.trending
        ))
    }

    private func search(_ prompt: String) async throws -> NaturalLanguageSearchResult {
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

    // MARK: - Names that are not a person's

    @Test("a well-known title or studio is not taken for a person who shares its name", arguments: [
        ("Marvel movies", "Avengers: Infinity War"),
        ("Pixar movies", "Toy Story"),
        ("Disney films", "Moana"),
        ("A24 movies", "Everything Everywhere All at Once"),
        ("Star Wars films", "Star Wars"),
        ("Harry Potter movies", "Harry Potter and the Philosopher's Stone"),
        ("Top Gun movies", "Top Gun: Maverick"),
        ("Batman movies", "The Batman"),
        ("Best Batman movies", "The Batman"),
        ("Christmas movies", "A Christmas Carol"),
        ("Rocky movies", "Rocky II"),
        ("Dune movie", "Dune"),
        ("Oppenheimer film", "Oppenheimer")
    ])
    func filmsByTitleOrStudio(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
        #expect(result.degradations.isEmpty)
    }

    @Test("a well-known person is not taken for a title or studio that shares their name", arguments: [
        ("Zendaya movies", "Dune"),
        ("Tarantino movies", "Pulp Fiction"),
        ("Denzel movies", "Training Day"),
        ("Cher movies", "Moonstruck"),
        ("movies starring Lucy", "Kill Bill: Vol. 1")
    ])
    func filmsByKnownPerson(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
    }

    @Test("a language gives films in it", arguments: [
        ("French films", "fr"), ("Japanese films", "ja"), ("Korean movies", "ko"), ("Cantonese movies", "cn"),
        ("Norwegian films", "no")
    ])
    func filmsByLanguage(_ prompt: String, code: String) async throws {
        let result = try await search(prompt)

        #expect(!result.movies.isEmpty)
        #expect(result.movies.allSatisfy { $0.originalLanguage == code })
    }

    @Test("a nationality gives series from that country")
    func seriesByCountry() async throws {
        let result = try await search("British tv shows")

        #expect(!result.tvSeries.isEmpty)
        #expect(result.tvSeries.allSatisfy { $0.originCountries.contains("GB") })
    }

    @Test("a title with an article in it is found where there is no language model")
    func titleWithArticle() async throws {
        let gated = GatedSearchPlanGenerator(deterministic: planner)

        let result = try await executor.execute(gated.plan(for: "Lord of the Rings movies"))

        #expect(result.movies.contains { $0.title == "The Lord of the Rings: The Return of the King" })
    }

    @Test("a name without capitals gives the same films where there is no language model")
    func lowercaseName() async throws {
        let gated = GatedSearchPlanGenerator(deterministic: planner)

        let lowercase = try await executor.execute(gated.plan(for: "tom hanks movies"))
        let capitalised = try await executor.execute(gated.plan(for: "Tom Hanks movies"))

        #expect(!lowercase.movies.isEmpty)
        #expect(lowercase.movies.map(\.id) == capitalised.movies.map(\.id))
    }

}
