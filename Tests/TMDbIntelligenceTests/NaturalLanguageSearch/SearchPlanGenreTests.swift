//
//  SearchPlanGenreTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "horror movies from the 80s": prompts that name a genre or a mood.
///
@Suite("Genres in prompts")
struct SearchPlanGenreTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a genre with \"movies\", \"shows\" or a plural of its own filters by it", arguments: [
        ("horror movies", SearchPlan(intent: .browse, genres: ["Horror"])),
        ("Sci-Fi films", SearchPlan(intent: .browse, genres: ["Science Fiction"])),
        ("war movies", SearchPlan(intent: .browse, genres: ["War"])),
        ("thrillers", SearchPlan(intent: .browse, genres: ["Thriller"])),
        ("Romantic comedies", SearchPlan(intent: .browse, genres: ["Romance", "Comedy"])),
        ("romcoms", SearchPlan(intent: .browse, genres: ["Romance", "Comedy"])),
        ("action and adventure movies", SearchPlan(intent: .browse, genres: ["Action", "Adventure"])),
        ("crime dramas", SearchPlan(intent: .browse, genres: ["Crime", "Drama"])),
        ("animated shows", SearchPlan(intent: .browse, mediaType: .tv, genres: ["Animation"])),
        ("drama series", SearchPlan(intent: .browse, mediaType: .tv, genres: ["Drama"])),
        ("reality shows", SearchPlan(intent: .browse, mediaType: .tv, genres: ["Reality"])),
        ("kids shows", SearchPlan(intent: .browse, mediaType: .tv, genres: ["Kids"]))
    ])
    func genre(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a mood gives a mood plan, with any genre beside it", arguments: [
        ("funny movies", SearchPlan(intent: .mood, moodTerm: "funny")),
        ("feel-good movies", SearchPlan(intent: .mood, moodTerm: "feel good")),
        ("feel good comedies", SearchPlan(intent: .mood, genres: ["Comedy"], moodTerm: "feel good")),
        ("scary movies from the 80s", SearchPlan(intent: .mood, moodTerm: "scary", date: .decade(1980))),
        ("movies that are funny", SearchPlan(intent: .mood, moodTerm: "funny")),
        ("cosy shows", SearchPlan(intent: .mood, mediaType: .tv, moodTerm: "cosy"))
    ])
    func mood(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("the date, runtime, rating and list word still count", arguments: [
        ("horror movies from the 80s", SearchPlan(intent: .browse, genres: ["Horror"], date: .decade(1980))),
        ("horror movies before last year", SearchPlan(
            intent: .browse, genres: ["Horror"], date: .yearsFromNow(start: nil, end: -2)
        )),
        ("horror movies before the last 5 years", SearchPlan(
            intent: .browse, genres: ["Horror"], date: .yearsFromNow(start: nil, end: -6)
        )),
        ("90s sci-fi movies", SearchPlan(intent: .browse, genres: ["Science Fiction"], date: .decade(1990))),
        ("recent thrillers", SearchPlan(intent: .browse, genres: ["Thriller"], date: .recent)),
        ("sci-fi movies under 2 hours", SearchPlan(
            intent: .browse, genres: ["Science Fiction"], runtimeMaxMinutes: 120
        )),
        ("horror movies over 2 hours", SearchPlan(intent: .browse, genres: ["Horror"], runtimeMinMinutes: 121)),
        ("thrillers no longer than 90 minutes", SearchPlan(
            intent: .browse, genres: ["Thriller"], runtimeMaxMinutes: 90
        )),
        ("horror movies rated above 8", SearchPlan(intent: .browse, genres: ["Horror"], minRating: 8)),
        ("comedies with a rating of 7 or higher", SearchPlan(intent: .browse, genres: ["Comedy"], minRating: 7)),
        ("popular horror movies", SearchPlan(intent: .browse, genres: ["Horror"], list: .popular)),
        ("upcoming horror movies", SearchPlan(intent: .browse, genres: ["Horror"], list: .upcoming)),
        ("top rated documentaries", SearchPlan(
            intent: .browse, genres: ["Documentary"], minRating: 7, list: .topRated
        )),
        ("trending comedy shows", SearchPlan(intent: .browse, mediaType: .tv, genres: ["Comedy"], list: .trending)),
        ("popular family movies from the 90s", SearchPlan(
            intent: .browse, genres: ["Family"], date: .decade(1990), list: .popular
        )),
        ("critically acclaimed dramas", SearchPlan(intent: .browse, genres: ["Drama"], minRating: 7)),
        ("well rated horror movies", SearchPlan(intent: .browse, genres: ["Horror"], minRating: 6.5)),
        ("highly rated horror movies", SearchPlan(
            intent: .browse, genres: ["Horror"], minRating: 7, list: .topRated
        )),
        ("horror movies with a rating over 8/10", SearchPlan(intent: .browse, genres: ["Horror"], minRating: 8)),
        ("horror movies at the cinema", SearchPlan(intent: .browse, genres: ["Horror"], list: .nowPlaying))
    ])
    func filters(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("\"best\" asks for a high rating and \"new\" for a recent release", arguments: [
        ("best thrillers of 2020", SearchPlan(
            intent: .browse, genres: ["Thriller"], date: .exactYear(2020), minRating: 7
        )),
        ("top 10 horror movies", SearchPlan(intent: .browse, genres: ["Horror"], minRating: 7)),
        ("10 best horror movies", SearchPlan(intent: .browse, genres: ["Horror"], minRating: 7)),
        // Films that are not out have no votes, so they have no rating.
        ("best upcoming horror movies", SearchPlan(intent: .browse, genres: ["Horror"], list: .upcoming)),
        ("popular new horror movies", SearchPlan(
            intent: .browse, genres: ["Horror"], date: .recent, list: .popular
        )),
        ("what are the best horror movies of all time?", SearchPlan(
            intent: .browse, genres: ["Horror"], minRating: 7
        )),
        ("new horror movies", SearchPlan(intent: .browse, genres: ["Horror"], date: .recent)),
        ("new comedies since 2015", SearchPlan(intent: .browse, genres: ["Comedy"], date: .since(2015)))
    ])
    func requestWords(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("the words around a request do not matter", arguments: [
        "show me some horror movies", "Find me a good horror movie", "I want to watch a horror film tonight",
        "Any good horror films, please?"
    ])
    func phrasing(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .browse, genres: ["Horror"]))
    }

    @Test("a nationality beside a genre still counts", arguments: [
        ("Korean horror movies", SearchPlan(intent: .browse, genres: ["Horror"], originalLanguage: "ko")),
        ("best French romantic comedies", SearchPlan(
            intent: .browse, genres: ["Romance", "Comedy"], originalLanguage: "fr", minRating: 7
        )),
        ("British crime dramas", SearchPlan(intent: .browse, genres: ["Crime", "Drama"], originCountry: "GB")),
        ("Hong Kong action movies", SearchPlan(intent: .browse, genres: ["Action"], originCountry: "HK"))
    ])
    func origin(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

}

// MARK: - Titles and other prompts

extension SearchPlanGenreTests {

    @Test("a title with a genre word in it is still a title", arguments: [
        "Scary Movie", "Scary Movie 3", "scary movie", "Superhero Movie", "Horror Express", "American Horror Story",
        "A History of Violence", "Family Guy", "War", "Western", "The Comedy", "Funny Girl", "Funny Games",
        "The Family", "Romance & Cigarettes", "Crime and Punishment", "Adventure Time", "Modern Family",
        "The Rocky Horror Picture Show", "Mystery Science Theater 3000", "Drama Queen", "Chill",
        "Date Night", "Unsolved Mysteries"
    ])
    func titles(_ prompt: String) async throws {
        let gated = GatedSearchPlanGenerator(deterministic: planner)

        #expect(try await gated.plan(for: prompt) == SearchPlan(intent: .find, title: prompt))
    }

    @Test("a prompt with a word nobody understands gets no plan of its own", arguments: [
        "zombie movies", "kids movies", "upcoming superhero movies", "horror movies in space", "Dark comedies",
        "horror movies without gore", "horror movies on Netflix", "Cold War movies", "horror or comedy movies",
        "comedies and thrillers", "horror movies and shows", "classic horror movies", "best horror movies of the month",
        "horror movies from last month", "cozy films for a rainy day", "thrillers with a twist",
        "horror movies rated R", "long horror movies", "Korean War movies", "Second World War movies",
        "korean war movies", "Spanish Civil War dramas", "Adventure Time series", "Adventure Time shows",
        "comedies with Adam Sandler from last month", "long horror movies before this year"
    ])
    func notUnderstood(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.genres.isEmpty ?? true)
        #expect(planner.confidentPlan(for: prompt)?.moodTerm == nil)
    }

    @Test("titles that a new genre or mood word is in are still confident ones", arguments: [
        "Date Night", "Unsolved Mysteries"
    ])
    func confidentTitles(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .find, title: prompt))
    }

    @Test("a genre word in a question about a title is part of the title")
    func titleQuestions() {
        #expect(planner.confidentPlan(for: "Date Night cast")?.intent == .castOf)
        #expect(planner.confidentPlan(for: "Unsolved Mysteries cast")?.intent == .castOf)
        #expect(planner.confidentPlan(for: "cast of Scary Movie") == SearchPlan(intent: .castOf, title: "Scary Movie"))
        #expect(planner.confidentPlan(for: "movies like Scary Movie") == SearchPlan(
            intent: .similar, mediaType: .movie, title: "Scary Movie"
        ))
    }

    @Test("every word read as a genre or mood also keeps a prompt from being read as a name")
    func cues() {
        let words = GenreLexicon.promptTerms.keys.filter { !GenreLexicon.tvSeriesTerms.keys.contains($0) }

        #expect(words.allSatisfy(SearchPlanLexicon.hasGenre))
        // "Date Night" is more often the film.
        let moods = MoodLexicon.knownTerms.map(SearchPlanLexicon.normalize).filter { $0 != "date night" }
        #expect(moods.allSatisfy(SearchPlanLexicon.hasMood))
    }

}

// MARK: - People

extension SearchPlanGenreTests {

    @Test("a genre with a person filters that person's titles", arguments: [
        ("comedy movies with Adam Sandler", SearchPlan(
            intent: .byPerson, people: ["Adam Sandler"], genres: ["Comedy"]
        )),
        ("action movies starring Tom Cruise", SearchPlan(
            intent: .byPerson, people: ["Tom Cruise"], genres: ["Action"]
        )),
        ("thrillers with Denzel Washington from the 90s", SearchPlan(
            intent: .byPerson, people: ["Denzel Washington"], genres: ["Thriller"], date: .decade(1990)
        )),
        ("90s comedies with Jim Carrey", SearchPlan(
            intent: .byPerson, people: ["Jim Carrey"], genres: ["Comedy"], date: .decade(1990)
        )),
        ("a western with Clint Eastwood", SearchPlan(
            intent: .byPerson, people: ["Clint Eastwood"], genres: ["Western"]
        )),
        ("horror movies directed by Jordan Peele", SearchPlan(
            intent: .byPerson, people: ["Jordan Peele"], crewRole: "Director", genres: ["Horror"]
        )),
        ("comedy shows with Tina Fey", SearchPlan(
            intent: .byPerson, mediaType: .tv, people: ["Tina Fey"], genres: ["Comedy"]
        )),
        ("new comedies with Adam Sandler", SearchPlan(
            intent: .byPerson, people: ["Adam Sandler"], genres: ["Comedy"], date: .recent
        )),
        ("funny movies with Bill Murray", SearchPlan(
            intent: .byPerson, people: ["Bill Murray"], moodTerm: "funny"
        ))
    ])
    func personAfter(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("\"by\" beside a genre only suggests the job, as it does without one")
    func maker() {
        var plan = SearchPlan(intent: .byPerson, people: ["Mel Brooks"], crewRole: "Director", genres: ["Comedy"])
        plan.isCrewRoleImplied = true

        #expect(planner.confidentPlan(for: "comedies by Mel Brooks") == plan)
    }

    @Test("a name in front of a genre is a person's too", arguments: [
        ("Tom Hanks comedies", SearchPlan(intent: .byPerson, people: ["Tom Hanks"], genres: ["Comedy"])),
        ("Best Will Ferrell comedies", SearchPlan(
            intent: .byPerson, people: ["Will Ferrell"], genres: ["Comedy"], minRating: 7
        )),
        ("Adam Sandler's comedies", SearchPlan(intent: .byPerson, people: ["Adam Sandler"], genres: ["Comedy"])),
        ("Tom Cruise action movies from the 90s", SearchPlan(
            intent: .byPerson, people: ["Tom Cruise"], genres: ["Action"], date: .decade(1990)
        )),
        ("popular Tom Hanks comedies", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks"], genres: ["Comedy"], list: .popular
        )),
        ("Tom Hanks, Meg Ryan comedies", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks, Meg Ryan"], genres: ["Comedy"]
        )),
        ("Gene Wilder and Richard Pryor comedies", SearchPlan(
            intent: .byPerson, people: ["Gene Wilder and Richard Pryor"], genres: ["Comedy"]
        ))
    ])
    func personBefore(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a name that may not be one is left to the language model when there is one", arguments: [
        ("tom hanks comedies", ["tom hanks"]),
        // Written like "Classic British comedies".
        ("Dawn French comedies", ["Dawn French"]),
        ("comedies with adam sandler", ["adam sandler"])
    ])
    func lowercaseName(_ prompt: String, people: [String]) {
        #expect(planner.confidentPlan(for: prompt) == nil)
        #expect(planner.tentativePlan(for: prompt) == SearchPlan(
            intent: .byPerson, people: people, genres: ["Comedy"]
        ))
    }

}

// MARK: - Similar titles

extension SearchPlanGenreTests {

    @Test("a genre in front of \"like X\" filters the similar titles", arguments: [
        (
            "comedies like Superbad",
            SearchPlan(intent: .similar, title: "Superbad", genres: ["Comedy"])
        ),
        ("latest thrillers like Heat", SearchPlan(
            intent: .similar, title: "Heat", genres: ["Thriller"], date: .recent
        )),
        ("horror movies like Scary Movie", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Scary Movie", genres: ["Horror"]
        )),
        ("90s thrillers similar to Heat", SearchPlan(
            intent: .similar, title: "Heat", genres: ["Thriller"], date: .decade(1990)
        )),
        ("crime shows like The Wire", SearchPlan(
            intent: .similar, mediaType: .tv, title: "The Wire", genres: ["Crime"]
        ))
    ])
    func similar(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("\"highly rated\" in front of \"like X\" is a minimum rating")
    func highlyRatedSimilar() {
        #expect(planner.confidentPlan(for: "highly rated movies like Inception") == SearchPlan(
            intent: .similar, mediaType: .movie, title: "Inception", minRating: 7, list: .topRated
        ))
    }

}
