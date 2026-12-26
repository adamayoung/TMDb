//
//  SearchPlanByPersonNameTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Where a person's name starts and ends in a prompt, when the planner has only
/// the prompt's shape to go on.
///
@Suite("By-person names")
struct SearchPlanByPersonNameTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    /// What `NLTagger` returned for each prompt on macOS 27.3.
    @Test("a name in the prompt is not replaced by a recognised one that is cut, padded or split", arguments: [
        ("movies with Michael B. Jordan", ["Michael"], "Michael B. Jordan"),
        ("Bong Joon Ho movies", ["Joon"], "Bong Joon Ho"),
        ("Tom hanks movies", ["Tom"], "Tom hanks"),
        ("Tarantino movies", ["Tarantino movies"], "Tarantino"),
        ("films starring Leonardo DiCaprio", ["starring Leonardo DiCaprio"], "Leonardo DiCaprio"),
        ("J.J. Abrams movies", ["J.J", "Abrams"], "J.J. Abrams"),
        ("films with Al Pacino & Robert De Niro", ["Al Pacino"], "Al Pacino & Robert De Niro")
    ])
    func recognisedNameDoesNotReplace(_ prompt: String, recognised: [String], name: String) {
        let extractor = MockPersonNameExtractor()
        extractor.result = recognised

        let plan = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: extractor,
            languageDetector: MockPromptLanguageDetector()
        ).confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == [name])
    }

    @Test("another person named after the first is kept", arguments: [
        ("movies starring Tom Hanks with Meg Ryan", ["Tom Hanks", "Meg Ryan"]),
        ("Tom Hanks movies from Steven Spielberg", ["Tom Hanks", "Steven Spielberg"])
    ])
    func secondPersonIsKept(_ prompt: String, names: [String]) {
        let extractor = MockPersonNameExtractor()
        extractor.result = names

        let plan = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: extractor,
            languageDetector: MockPromptLanguageDetector()
        ).confidentPlan(for: prompt)

        #expect(plan?.people == names)
    }

    @Test("a recognised name is used when the prompt's shape gives none", arguments: [
        ("films Bruce Willis has been in", "Bruce Willis"),
        ("what movies has Zendaya been in", "Zendaya"),
        ("I want to watch a Tom Hanks movie", "Tom Hanks")
    ])
    func recognisedNameFillsIn(_ prompt: String, name: String) {
        let extractor = MockPersonNameExtractor()
        extractor.result = [name]

        let plan = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: extractor,
            languageDetector: MockPromptLanguageDetector()
        ).confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == [name])
    }

    /// Whether "Best" asks for Tom Hanks' films or starts a title, as "Top" does
    /// in "Top Gun movies", is for the executor to find out from TMDb.
    @Test("words in front of a name stay with it for the executor to weigh", arguments: [
        ("Show me Tom Hanks movies", "Show me Tom Hanks"),
        ("show me Tom Hanks movies", "show me Tom Hanks"),
        ("Any Brad Pitt movies?", "Any Brad Pitt"),
        ("Best Tom Hanks movies", "Best Tom Hanks"),
        ("List all Tom Hanks films", "List all Tom Hanks"),
        ("Top Gun movies", "Top Gun"),
        ("Get Out movies", "Get Out"),
        ("Eve Best movies", "Eve Best"),
        ("Tom Hanks movies", "Tom Hanks")
    ])
    func leadingWords(_ prompt: String, name: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == [name])
    }

    @Test("a common word before \"movies\" is not a person", arguments: [
        "Best movies", "New movies", "Latest movies", "Good movies", "Top 10 movies",
        "Most watched movies", "More movies", "Best new films", "Great TV shows"
    ])
    func commonWords(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.intent != .byPerson)
    }

    @Test("a name after a lead ends where a description of the films starts", arguments: [
        ("movies with Tom Hanks that are critically acclaimed", "Tom Hanks"),
        ("movies with Tom Hanks with good ratings", "Tom Hanks"),
        ("movies starring Tom Hanks which are well reviewed", "Tom Hanks")
    ])
    func trailingDescription(_ prompt: String, name: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.people == [name])
        #expect(plan?.minRating != nil)
    }

    @Test("a closing please or thanks is not part of what is asked for", arguments: [
        ("cast of Breaking Bad please", SearchPlan.Intent.castOf, "Breaking Bad"),
        ("cast of Gladiator, please", .castOf, "Gladiator"),
        ("the cast of Gladiator thanks", .castOf, "Gladiator"),
        ("who directed Jaws, please?", .crewRole, "Jaws"),
        ("tell me the cast of \"Breaking Bad\" please", .castOf, "Breaking Bad"),
        ("who directed Jaws thank you", .crewRole, "Jaws"),
        ("who directed Dune in 1984 please", .crewRole, "Dune"),
        ("movies like Heat, thanks!", .similar, "Heat"),
        ("Inception please", .find, "Inception"),
        ("cast of Say Please", .castOf, "Say Please"),
        ("Please", .find, "Please"),
        ("thanks", .find, "thanks")
    ])
    func courtesy(_ prompt: String, intent: SearchPlan.Intent, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == intent)
        #expect(plan?.title == title)
    }

    // MARK: - Tentative names

    @Test("a name without capitals, or with an article, gets a tentative plan", arguments: [
        ("Lord of the Rings movies", SearchPlan(intent: .byPerson, people: ["Lord of the Rings"])),
        ("tom hanks movies", SearchPlan(intent: .byPerson, people: ["tom hanks"])),
        ("best tom hanks movies", SearchPlan(intent: .byPerson, people: ["best tom hanks"])),
        ("the best tom hanks movies", SearchPlan(intent: .byPerson, people: ["best tom hanks"])),
        ("the office shows", SearchPlan(intent: .byPerson, mediaType: .tv, people: ["the office"])),
        ("tom hanks movies from the 90s", SearchPlan(intent: .byPerson, people: ["tom hanks"], date: .decade(1990))),
        ("bryan cranston tv shows", SearchPlan(intent: .byPerson, mediaType: .tv, people: ["bryan cranston"]))
    ])
    func tentativeName(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == nil)
        #expect(planner.tentativePlan(for: prompt) == plan)
    }

    @Test("one word without a capital is more likely a description", arguments: [
        "zombie movies", "best zombie movies", "the best movies", "The Best movies", "the latest films", "good movies",
        "horror stories", "fight club", "cast of jaws"
    ])
    func noTentativeName(_ prompt: String) {
        #expect(planner.tentativePlan(for: prompt) == nil)
    }

    @Test("a prompt in another language gets no tentative plan")
    func tentativeNonEnglish() {
        let detector = MockPromptLanguageDetector()
        detector.isNonEnglish = true
        let planner = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: MockPersonNameExtractor(),
            languageDetector: detector
        )

        #expect(planner.tentativePlan(for: "tom hanks movies") == nil)
    }

    @Test("a closing please after a name is not part of the name")
    func courtesyAfterName() {
        #expect(planner.confidentPlan(for: "Tom Hanks movies please")?.people == ["Tom Hanks"])
        #expect(planner.confidentPlan(for: "movies with Tom Hanks, thanks")?.people == ["Tom Hanks"])
    }

}
