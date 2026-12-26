//
//  SearchPlanMinimumFilterTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("Minimum runtimes and ratings in a plan")
struct SearchPlanMinimumFilterTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a person's films take a minimum runtime or rating", arguments: [
        ("Tom Hanks movies over 2 hours", 121, nil),
        ("Tom Hanks movies longer than 2 hours", 121, nil),
        ("Tom Hanks movies more than 2 hours long", 121, nil),
        ("Tom Hanks movies at least 2 hours long", 120, nil),
        ("Tom Hanks movies 2 hours or longer", 120, nil),
        ("movies with Tom Hanks at least 2 hours long", 120, nil),
        ("movies starring Tom Hanks longer than 2 hours", 121, nil),
        ("Tom Hanks movies rated over 8", nil, 8),
        ("Tom Hanks movies rated 7 or higher", nil, 7),
        ("Tom Hanks movies with a rating above 7.5", nil, 7.5),
        ("movies with Tom Hanks rating above 7.5", nil, 7.5),
        ("Tom Hanks movies over 2 hours rated over 8", 121, 8),
        ("popular Tom Hanks movies over 2 hours", 121, nil)
    ] as [(String, Int?, Double?)])
    func byPerson(_ prompt: String, runtimeMin: Int?, minRating: Double?) throws {
        let plan = try #require(planner.confidentPlan(for: prompt))

        #expect(plan.intent == .byPerson)
        #expect(plan.people == ["Tom Hanks"])
        #expect(plan.runtimeMinMinutes == runtimeMin)
        #expect(plan.runtimeMaxMinutes == nil)
        #expect(plan.minRating == minRating)
    }

    @Test("films from a country take a minimum runtime and rating")
    func origin() {
        let plan = planner.confidentPlan(for: "French films over 2 hours rated over 7")

        #expect(plan == SearchPlan(intent: .browse, originalLanguage: "fr", runtimeMinMinutes: 121, minRating: 7))
    }

    @Test("a list takes a minimum runtime or rating", arguments: [
        ("popular movies over 2 hours", SearchPlan(intent: .browse, mediaType: .movie, runtimeMinMinutes: 121)),
        ("popular movies longer than 3 hours", SearchPlan(intent: .browse, mediaType: .movie, runtimeMinMinutes: 181)),
        (
            "popular movies over 2 hours from the 90s",
            SearchPlan(intent: .browse, mediaType: .movie, date: .decade(1990), runtimeMinMinutes: 121)
        ),
        (
            "popular movies at least 2 hours long from 2010",
            SearchPlan(intent: .browse, mediaType: .movie, date: .exactYear(2010), runtimeMinMinutes: 120)
        ),
        (
            "popular movies between 90 minutes and 2 hours",
            SearchPlan(intent: .browse, mediaType: .movie, runtimeMinMinutes: 90, runtimeMaxMinutes: 120)
        ),
        ("popular movies rated over 8", SearchPlan(intent: .browse, mediaType: .movie, minRating: 8)),
        ("popular shows rated 7 or higher", SearchPlan(intent: .browse, mediaType: .tv, minRating: 7)),
        ("top rated movies with a rating above 8.5", SearchPlan(intent: .browse, mediaType: .movie, minRating: 8.5))
    ])
    func list(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a list of what is out now or soon keeps its dates beside a filter", arguments: [
        (
            "now playing movies rated over 7",
            SearchPlan(intent: .browse, mediaType: .movie, minRating: 7, list: .nowPlaying)
        ),
        (
            "upcoming movies over 2 hours",
            SearchPlan(intent: .browse, mediaType: .movie, runtimeMinMinutes: 121, list: .upcoming)
        ),
        (
            "upcoming movies under 2 hours",
            SearchPlan(intent: .browse, mediaType: .movie, runtimeMaxMinutes: 120, list: .upcoming)
        ),
        ("trending movies rated over 7", SearchPlan(intent: .browse, mediaType: .movie, minRating: 7))
    ])
    func currentList(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a list of series on now keeps its filter and is still about now")
    func currentTVList() {
        #expect(planner.confidentPlan(for: "shows airing today rated over 8")
            == SearchPlan(intent: .browse, mediaType: .tv, minRating: 8, list: .airingToday))
    }

    @Test("a list that is only highly rated stays a list")
    func ratedList() {
        #expect(planner.confidentPlan(for: "highly rated movies")?.intent == .list)
    }

    @Test("a filter is enough to ask for by itself", arguments: [
        ("movies rated over 8", SearchPlan(intent: .browse, mediaType: .movie, minRating: 8)),
        ("movies with a rating above 7.5", SearchPlan(intent: .browse, mediaType: .movie, minRating: 7.5)),
        ("movies longer than 3 hours", SearchPlan(intent: .browse, mediaType: .movie, runtimeMinMinutes: 181))
    ])
    func onlyAFilter(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a title ends before a minimum", arguments: [
        "movies like Heat longer than 2 hours", "movies like Heat at least 2 hours long",
        "movies like Heat between 90 minutes and 2 hours", "movies like Heat rated over 8",
        "movies like Heat with a rating above 7.5"
    ])
    func titleBeforeMinimum(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.title == "Heat")
    }

    @Test("a title that looks like a minimum stays whole", arguments: [
        "127 Hours", "The Score", "More Than a Game", "Over the Top", "48 Hrs.", "Mad Max", "30 Minutes or Less"
    ])
    func titleLikeAMinimum(_ title: String) {
        #expect(planner.confidentPlan(for: "cast of \(title)")?.title == title.trimmingCharacters(in: ["."]))
    }

    @Test("a title that is a runtime follows the movie")
    func runtimeTitleAfterTheMovie() {
        #expect(planner.confidentPlan(for: "cast of the movie 30 Minutes or Less")?.title == "30 Minutes or Less")
    }

    @Test("a maximum from the model becomes the minimum the prompt gives", arguments: [
        ("popular movies over 2 hours", 121, nil),
        ("movies over 3 hours", 181, nil),
        ("horror movies between 90 minutes and 2 hours", 90, 120),
        ("scary movies", nil, nil)
    ] as [(String, Int?, Int?)])
    func grounded(_ prompt: String, runtimeMin: Int?, runtimeMax: Int?) {
        let raw = SearchPlan(intent: .browse, runtimeMinMinutes: 15, runtimeMaxMinutes: 180)

        let plan = PromptGrounder.ground(raw, prompt: prompt)

        #expect(plan.runtimeMinMinutes == runtimeMin)
        #expect(plan.runtimeMaxMinutes == runtimeMax)
    }

}
