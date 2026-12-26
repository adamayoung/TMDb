//
//  SearchPlanCombinationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "best Korean thrillers with Song Kang-ho from the 2010s": prompts that put several
/// parts together, each of which must be read whatever stands beside it.
///
@Suite("Combinations of parts in a prompt")
struct SearchPlanCombinationTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    private static func implied(_ name: String) -> SearchPlan.CrewCredit {
        var credit = SearchPlan.CrewCredit(name: name, role: "Director")
        credit.isRoleImplied = true
        return credit
    }

    // MARK: - No name

    @Test("a date, runtime, nationality or quality is enough by itself", arguments: [
        ("movies from last year", SearchPlan(intent: .browse, mediaType: .movie, date: .lastYear)),
        ("movies from the 90s", SearchPlan(intent: .browse, mediaType: .movie, date: .decade(1990))),
        ("90s movies", SearchPlan(intent: .browse, mediaType: .movie, date: .decade(1990))),
        ("this year's best movies", SearchPlan(intent: .browse, mediaType: .movie, date: .thisYear, minRating: 7)),
        ("best movies of the 80s", SearchPlan(intent: .browse, mediaType: .movie, date: .decade(1980), minRating: 7)),
        ("shows from 2019", SearchPlan(intent: .browse, mediaType: .tv, date: .exactYear(2019))),
        ("movies under 90 minutes", SearchPlan(intent: .browse, mediaType: .movie, runtimeMaxMinutes: 90)),
        ("movies rated above 8", SearchPlan(intent: .browse, mediaType: .movie, minRating: 8)),
        ("new movies", SearchPlan(intent: .browse, mediaType: .movie, date: .recent)),
        ("latest tv shows", SearchPlan(intent: .browse, mediaType: .tv, date: .recent)),
        ("Best new films", SearchPlan(intent: .browse, mediaType: .movie, date: .recent, minRating: 7))
    ])
    func filtersAlone(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("\"best\" with nothing beside it is the top rated list", arguments: [
        ("best movies", SearchPlan.MediaType.movie), ("top 10 movies", .movie), ("the best films", .movie),
        ("best movies of all time", .movie), ("best tv shows", .tv)
    ])
    func best(_ prompt: String, mediaType: SearchPlan.MediaType) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .list, mediaType: mediaType, list: .topRated))
    }

    @Test("parts without a name stand together in any order", arguments: [
        ("best French thrillers under 2 hours", SearchPlan(
            intent: .browse, genres: ["Thriller"], originalLanguage: "fr", runtimeMaxMinutes: 120, minRating: 7
        )),
        ("popular Korean horror movies since 2015", SearchPlan(
            intent: .browse, genres: ["Horror"], originalLanguage: "ko", date: .since(2015), list: .popular
        )),
        ("movies from the 80s that are funny", SearchPlan(intent: .mood, moodTerm: "funny", date: .decade(1980))),
        ("horror and comedy movies", SearchPlan(intent: .browse, genres: ["Horror", "Comedy"])),
        ("new British crime shows", SearchPlan(
            intent: .browse, mediaType: .tv, genres: ["Crime"], originCountry: "GB", date: .recent
        ))
    ])
    func noName(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    // MARK: - One name

    @Test("a name before \"movies\" keeps every part beside it", arguments: [
        ("best Tom Hanks movies from the 90s", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks"], date: .decade(1990), minRating: 7
        )),
        ("latest Marvel movies", SearchPlan(intent: .byPerson, people: ["Marvel"], date: .recent)),
        ("latest James Bond movie", SearchPlan(intent: .byPerson, people: ["James Bond"], date: .recent)),
        ("popular Tom Hanks comedies from the 90s under 2 hours", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks"], genres: ["Comedy"], date: .decade(1990),
            runtimeMaxMinutes: 120, list: .popular
        )),
        ("funny Bill Murray movies", SearchPlan(intent: .byPerson, people: ["Bill Murray"], moodTerm: "funny")),
        ("90s Tom Hanks movies", SearchPlan(intent: .byPerson, people: ["Tom Hanks"], date: .decade(1990)))
    ])
    func nameBefore(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a name after a phrase keeps every part beside it", arguments: [
        ("French movies with Omar Sy", SearchPlan(intent: .byPerson, people: ["Omar Sy"], originalLanguage: "fr")),
        ("best movies with Tom Hanks", SearchPlan(intent: .byPerson, people: ["Tom Hanks"], minRating: 7)),
        ("90s movies starring Tom Hanks", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks"], date: .decade(1990)
        )),
        ("show me movies with Tom Hanks", SearchPlan(intent: .byPerson, people: ["Tom Hanks"])),
        ("I'm looking for movies with Tom Hanks", SearchPlan(intent: .byPerson, people: ["Tom Hanks"])),
        ("best Korean thrillers directed by Bong Joon Ho since 2000", SearchPlan(
            intent: .byPerson, people: ["Bong Joon Ho"], crewRole: "Director", genres: ["Thriller"],
            originalLanguage: "ko", date: .since(2000), minRating: 7
        )),
        ("tv shows by Ryan Murphy", SearchPlan(intent: .byPerson, mediaType: .tv, people: ["Ryan Murphy"]))
    ])
    func nameAfter(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("\"by\" and \"from\" name whoever made the films", arguments: [
        "movies by Pixar", "movies from Pixar"
    ])
    func maker(_ prompt: String) {
        var plan = SearchPlan(intent: .byPerson, people: ["Pixar"], crewRole: "Director")
        plan.isCrewRoleImplied = true

        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a question about somebody's films names them", arguments: [
        ("films Bruce Willis has been in", ["Bruce Willis"], nil),
        ("what movies has zendaya been in", ["zendaya"], nil),
        ("what has Tom Hanks been in since 2015", ["Tom Hanks"], nil),
        ("what has Christopher Nolan directed", ["Christopher Nolan"], "Director"),
        ("what films has Denis Villeneuve directed", ["Denis Villeneuve"], "Director"),
        ("Tom Hanks filmography", ["Tom Hanks"], String?.none)
    ])
    func filmography(_ prompt: String, people: [String], crewRole: String?) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == people)
        #expect(plan?.crewRole == crewRole)
    }

    // MARK: - Two names

    @Test("two names each keep their own relation", arguments: [
        ("Marvel movies directed by Taika Waititi", SearchPlan(
            intent: .byPerson, people: ["Marvel"], crew: [.init(name: "Taika Waititi", role: "Director")]
        )),
        ("James Bond movies with Daniel Craig", SearchPlan(intent: .byPerson, people: ["James Bond", "Daniel Craig"])),
        ("Tom Hanks comedies directed by Nora Ephron", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks"], crew: [.init(name: "Nora Ephron", role: "Director")],
            genres: ["Comedy"]
        )),
        ("Tom Hanks movies from Pixar", SearchPlan(intent: .byPerson, people: ["Tom Hanks"], crew: [implied("Pixar")])),
        ("movies starring and directed by Clint Eastwood", SearchPlan(
            intent: .byPerson, people: ["Clint Eastwood"], crew: [.init(name: "Clint Eastwood", role: "Director")]
        ))
    ])
    func twoNames(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    // MARK: - Similar titles

    @Test("\"like X\" keeps the parts beside it", arguments: [
        ("movies like Inception with Tom Hanks", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Inception", people: ["Tom Hanks"]
        )),
        ("Pixar movies like Up", SearchPlan(intent: .similar, mediaType: .movie, title: "Up", people: ["Pixar"])),
        ("Korean movies like Parasite", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Parasite", originalLanguage: "ko"
        )),
        ("movies like Inception directed by Christopher Nolan", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Inception", people: ["Christopher Nolan"], crewRole: "Director"
        )),
        ("best scary movies like Get Out", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Get Out", moodTerm: "scary", minRating: 7
        ))
    ])
    func similar(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a title with \"with\" in it stays whole", arguments: [
        "Dances with Wolves", "Gone with the Wind", "Interview with the Vampire"
    ])
    func similarTitle(_ title: String) {
        #expect(planner.confidentPlan(for: "movies like \(title)") == SearchPlan(
            intent: .similar, mediaType: .movie, title: title
        ))
    }

    // MARK: - Uncertain names

    @Test("a word that may be a name or a description gets a tentative plan", arguments: [
        ("A24 horror movies", ["A24"], ["Horror"]),
        ("Dark comedies", ["Dark"], ["Comedy"]),
        ("zombie comedies", ["zombie"], ["Comedy"]),
        ("disney animated movies", ["disney"], ["Animation"])
    ])
    func oneWord(_ prompt: String, people: [String], genres: [String]) {
        #expect(planner.confidentPlan(for: prompt) == nil)
        #expect(planner.tentativePlan(for: prompt) == SearchPlan(intent: .byPerson, people: people, genres: genres))
    }

    // MARK: - Not read

    @Test("a prompt with a word that has no meaning here is not half read", arguments: [
        "horror movies on Netflix", "movies about space", "comedies set in Paris", "horror or comedy movies",
        "movies without Tom Hanks", "Tom Hanks movies but not comedies", "horror movies my kids like",
        "Tom Hanks movies before last year", "zombie movies", "movies with subtitles", "popular movies by genre"
    ])
    func notRead(_ prompt: String) {
        #expect(TitleRequest(prompt) == nil)
    }

    @Test("a title is not a request", arguments: [
        "Scary Movie", "scary movie", "Bee Movie", "The LEGO Movie", "Top Gun", "New Girl", "The Best Man",
        "Last Year at Marienbad", "Modern Family", "Batman: The Animated Series", "A Star Is Born",
        "Tom Hanks", "Directed by John Ford", "Dances with Wolves", "Movie 43", "Show Me a Hero"
    ])
    func title(_ prompt: String) {
        #expect(TitleRequest(prompt) == nil)
    }

    @Test("a question about a title is not a request for titles", arguments: [
        "who directed Jaws", "Jaws cast", "cast of Scary Movie", "who is in Horror Express", "cast of Tom Hanks movies"
    ])
    func question(_ prompt: String) {
        #expect(TitleRequest(prompt) == nil)
    }

}
