//
//  SearchPlanSimilarPromptTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDbIntelligence

///
/// How the planner reads "movies like X" and its relatives.
///
@Suite("SearchPlan similar prompts")
struct SearchPlanSimilarPromptTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("the words before the title say what to return", arguments: [
        ("movies like Inception", .movie),
        ("films similar to Fight Club", .movie),
        ("shows like Inception", .tv),
        ("TV series like The Crown", .tv),
        ("show me movies like Up", .movie),
        ("movies like the show Westworld", .movie),
        ("shows like the movie Inception", .tv),
        ("movies like The Truman Show", .movie),
        ("something like the show Dark", .tv),
        ("something like the movie Heat", .movie),
        ("something like The Matrix", nil),
        ("movies and shows like Inception", nil),
        ("recommendations based on The Office", nil)
    ] as [(String, SearchPlan.MediaType?)])
    func kindToReturn(_ prompt: String, mediaType: SearchPlan.MediaType?) throws {
        let plan = try #require(planner.confidentPlan(for: prompt))

        #expect(plan.intent == .similar)
        #expect(plan.mediaType == mediaType)
    }

    @Test("a trailing but clause is not part of the title", arguments: [
        ("movies like Inception but scarier", "Inception"),
        ("movies like Inception, but with a happy ending", "Inception"),
        ("something like The Matrix but not so long", "The Matrix"),
        ("Die Hard but funnier", "Die Hard"),
        ("The Dark Knight, but more realistic", "The Dark Knight")
    ])
    func butClause(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
        #expect(plan?.date == nil)
    }

    @Test("a but in a title stays in it", arguments: [
        ("movies like Anyone But You", "Anyone But You"),
        ("movies like anyone but you", "anyone but you"),
        ("movies like nothing but trouble", "nothing but trouble"),
        ("movies like But I'm a Cheerleader", "But I'm a Cheerleader"),
        ("movies like Gone But Not Forgotten", "Gone But Not Forgotten"),
        ("movies like Anyone But You but funnier", "Anyone But You")
    ])
    func butInTitle(_ prompt: String, title: String) {
        #expect(planner.confidentPlan(for: prompt)?.title == title)
    }

    @Test("a but clause that is a date still filters", arguments: [
        "movies like Heat but from the 90s", "movies like Heat from the 90s but funnier"
    ])
    func butClauseDate(_ prompt: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == "Heat")
        #expect(plan?.date == .decade(1990))
    }

    @Test("a but clause does not make a title of other prompts", arguments: [
        "horror movies but funnier", "popular movies but scarier", "movies but funnier",
        "movies with Tom Hanks but funnier"
    ])
    func butClauseWithoutTitle(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.intent != .similar)
    }

    @Test("a title with a but and no comparison is a plain title", arguments: [
        "Anyone But You", "nothing but trouble", "gone but not forgotten"
    ])
    func bareTitleWithBut(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .find, title: prompt))
    }

    @Test("it means the title named earlier", arguments: [
        ("I loved Arrival, any movies like it?", "Arrival", .movie),
        ("I loved Arrival. What are some films like that?", "Arrival", .movie),
        ("Loved Arrival, shows like that one please", "Arrival", .tv),
        ("i loved arrival, any movies like it", "arrival", .movie),
        ("I've just watched Arrival - something like it but funnier", "Arrival", nil),
        ("I loved Arrival and want more movies like it", "Arrival", .movie),
        ("I loved Pride and Prejudice and want more movies like it", "Pride and Prejudice", .movie),
        ("I loved Crouching Tiger, Hidden Dragon. Any movies like it?", "Crouching Tiger, Hidden Dragon", .movie),
        ("I really enjoyed the show Dark, any movies like it?", "Dark", .movie),
        ("I loved Dr. Strangelove, any movies like it?", "Dr. Strangelove", .movie),
        ("I loved Monsters, Inc. Any movies like it?", "Monsters, Inc", .movie),
        (
            "I loved Crouching Tiger, Hidden Dragon and want more movies like it",
            "Crouching Tiger, Hidden Dragon",
            .movie
        ),
        ("I just finished watching Breaking Bad, any shows like it?", "Breaking Bad", .tv),
        ("I watched Arrival last night, any movies like it?", "Arrival", .movie),
        ("I loved Arrival so much. Any movies like it?", "Arrival", .movie),
        ("I loved Arrival but it was slow, any movies like it?", "Arrival", .movie),
        ("I loved Arrival, any movies like it out there?", "Arrival", .movie),
        ("I loved Arrival, any movies like it on Netflix?", "Arrival", .movie)
    ] as [(String, String, SearchPlan.MediaType?)])
    func titleNamedEarlier(_ prompt: String, title: String, mediaType: SearchPlan.MediaType?) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
        #expect(plan?.mediaType == mediaType)
    }

    @Test("a year given for the earlier title does not filter what is like it")
    func yearOfTitleNamedEarlier() {
        let described = planner.confidentPlan(for: "I loved Dune from 1984, any movies like it?")
        #expect(described?.title == "Dune")
        #expect(described?.date == nil)

        let filtered = planner.confidentPlan(for: "I loved Dune, any movies like it from the 90s?")
        #expect(filtered?.title == "Dune")
        #expect(filtered?.date == .decade(1990))
    }

    @Test("there is no plan for it when no title came before", arguments: [
        "more movies like that one", "movies like it", "shows like this", "movies like that movie",
        "movies like it but scarier", "Hey, any movies like it?", "I loved it, any movies like it?"
    ])
    func nothingNamedEarlier(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
    }

    @Test("a title that starts with it is not a pointer", arguments: [
        ("movies like It", "It"), ("movies like it follows", "it follows"),
        ("movies like it ends with us", "it ends with us"), ("movies like that thing you do", "that thing you do")
    ])
    func titleStartingWithIt(_ prompt: String, title: String) {
        #expect(planner.confidentPlan(for: prompt)?.title == title)
    }

    @Test("extra spaces do not hide the lead")
    func extraSpaces() {
        #expect(planner.confidentPlan(for: "movies  like\tInception")?.title == "Inception")
    }

    @Test("a prompt written as a title that starts Something Like is looked up as one", arguments: [
        "Something Like Summer", "Something Like a War"
    ])
    func somethingLikeTitle(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .find, title: prompt))
    }

    @Test("something like a title is still a similar prompt", arguments: [
        ("something like The Matrix", "The Matrix"),
        ("Something like The Matrix", "The Matrix"),
        ("Something Like Heat From The 90s", "Heat"),
        ("Something Like Heat but funnier", "Heat")
    ])
    func somethingLikeTitleNamed(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
    }

    @Test("a model plan does not take it as a title")
    func groundingDropsPronounTitle() {
        let plan = SearchPlan(intent: .similar, mediaType: .movie, title: "that one")

        #expect(PromptGrounder.ground(plan, prompt: "more movies like that one").title == nil)
    }

    @Test("a model plan that capitalises it still names no title")
    func groundingUsesTheTypedCapital() {
        let plan = SearchPlan(intent: .similar, mediaType: .movie, title: "It")

        #expect(PromptGrounder.ground(plan, prompt: "more movies like it").title == nil)
        #expect(PromptGrounder.ground(plan, prompt: "more movies like It").title == "It")
    }

}
