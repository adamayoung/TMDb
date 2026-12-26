//
//  SearchPlanDescribedTitleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Plans for questions whose title comes with words that describe it. The plan keeps
/// those words in the title, and the executor finds out whether they belong to it.
///
@Suite("Search plans for described titles")
struct SearchPlanDescribedTitleTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a question about a title that ends in a word for a series gets a plan", arguments: [
        ("cast of the office tv show", SearchPlan.Intent.castOf, "the office tv show"),
        ("cast of The Office the show", .castOf, "The Office the show"),
        ("cast of Fargo the series", .castOf, "Fargo the series"),
        ("cast of Fargo (TV series)", .castOf, "Fargo (TV series)"),
        ("cast of Stranger Things, the show", .castOf, "Stranger Things, the show"),
        ("who directed the Chernobyl series", .crewRole, "the Chernobyl series"),
        ("cast of the new Shogun series", .castOf, "the new Shogun series"),
        ("who directed The Chernobyl Series", .crewRole, "The Chernobyl Series"),
        ("cast of Star Trek the original series", .castOf, "Star Trek the original series"),
        ("cast of Fargo (series)", .castOf, "Fargo (series)"),
        ("cast of The Truman Show", .castOf, "The Truman Show"),
        ("cast of Fargo tv show from 2014", .castOf, "Fargo tv show")
    ])
    func seriesAtEnd(_ prompt: String, intent: SearchPlan.Intent, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == intent)
        #expect(plan?.title == title)
    }

    @Test("a question that may be about a person's series is still mixed", arguments: [
        "cast of Pedro Pascal shows", "cast of Pedro Pascal tv shows", "cast of the latest Pedro Pascal series",
        "cast of Pedro Pascal series", "cast of the new series", "cast of the original series",
        "cast of the Netflix series", "cast of the best tv show", "cast of the tv series", "cast of a tv show from 1995"
    ])
    func personsSeriesAbstains(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
    }

    @Test("words in front of a title stay in it", arguments: [
        ("who directed the 1984 Dune", "the 1984 Dune"),
        ("who directed the original Suspiria", "the original Suspiria"),
        ("who's in the Netflix show Dark", "the Netflix show Dark"),
        ("hey, who was the director of Alien again?", "Alien again")
    ])
    func wordsInFront(_ prompt: String, title: String) {
        #expect(planner.confidentPlan(for: prompt)?.title == title)
    }

    @Test("a decade at the end of a title in a cast or crew question stays in it", arguments: [
        ("cast of I Love the 80s", "I Love the 80s"),
        ("who directed Batman 60s", "Batman 60s")
    ])
    func decadeAtEnd(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == title)
        #expect(plan?.date == nil)
    }

    @Test("a decade with a word such as from in front is still a date")
    func decadeAfterMarker() {
        let plan = planner.confidentPlan(for: "cast of Batman from the 60s")

        #expect(plan?.title == "Batman")
        #expect(plan?.date == .decade(1960))
    }

    @Test("the show or the movie in front of a title still picks the kind")
    func kindInFront() {
        let show = planner.confidentPlan(for: "cast of the show The Crown")
        let movie = planner.confidentPlan(for: "cast of the movie Jaws")

        #expect(show?.title == "The Crown")
        #expect(show?.mediaType == .tv)
        #expect(movie?.title == "Jaws")
        #expect(movie?.mediaType == .movie)
    }

}
