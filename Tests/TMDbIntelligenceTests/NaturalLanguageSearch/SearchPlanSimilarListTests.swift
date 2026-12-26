//
//  SearchPlanSimilarListTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDbIntelligence

///
/// How the planner reads a list word beside a title to find others like, as in
/// "popular movies like Inception".
///
@Suite("SearchPlan list words in similar prompts")
struct SearchPlanSimilarListTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a list word in front of the title narrows what is like it", arguments: [
        ("popular movies like Inception", "Inception", .movie, .popular),
        ("what are the most popular films similar to Fight Club?", "Fight Club", .movie, .popular),
        ("trending movies like Inception", "Inception", .movie, .trending),
        ("trending movies this week similar to Inception", "Inception", .movie, .trendingThisWeek),
        ("upcoming movies like Dune", "Dune", .movie, .upcoming),
        ("upcoming shows like Breaking Bad", "Breaking Bad", .tv, .upcoming),
        ("now playing movies like Dune", "Dune", .movie, .nowPlaying),
        ("new releases similar to Dune", "Dune", nil, .nowPlaying),
        ("popular shows like the movie Inception", "Inception", .tv, .popular),
        ("I loved Arrival, any popular movies like it?", "Arrival", .movie, .popular)
    ] as [(String, String, SearchPlan.MediaType?, SearchPlan.ListKind)])
    func listWordBeforeTitle(
        _ prompt: String,
        title: String,
        mediaType: SearchPlan.MediaType?,
        list: SearchPlan.ListKind
    ) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
        #expect(plan?.mediaType == mediaType)
        #expect(plan?.list == list)
    }

    @Test("a list word after the title is not part of it", arguments: [
        ("movies like Inception that are popular", "Inception", .popular),
        ("movies like Inception that are really popular right now", "Inception", .popular),
        ("movies like Inception which are trending", "Inception", .trending),
        ("movies like Inception but popular", "Inception", .popular),
        ("movies like Inception that are popular but scarier", "Inception", .popular),
        ("movies like Dune in cinemas", "Dune", .nowPlaying),
        ("movies like Dune that are still in theaters", "Dune", .nowPlaying),
        ("movies like Dune out now", "Dune", .nowPlaying),
        ("movies like Dune that are now playing", "Dune", .nowPlaying),
        ("movies like Dune but now playing", "Dune", .nowPlaying),
        ("movies like Dune currently in cinemas", "Dune", .nowPlaying),
        ("movies like Dune coming soon", "Dune", .upcoming),
        ("shows like Breaking Bad airing today", "Breaking Bad", .airingToday),
        ("I loved Arrival, any movies like it in cinemas?", "Arrival", .nowPlaying),
        ("I loved Arrival, any movies like it that are popular?", "Arrival", .popular),
        ("comedies like Superbad that are popular", "Superbad", .popular)
    ] as [(String, String, SearchPlan.ListKind)])
    func listWordAfterTitle(_ prompt: String, title: String, list: SearchPlan.ListKind) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
        #expect(plan?.list == list)
    }

    @Test("top rated is a minimum rating on either side of the title", arguments: [
        "top rated shows like Breaking Bad", "shows like Breaking Bad that are top-rated",
        "shows like Breaking Bad that are popular and highly rated"
    ])
    func topRated(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .similar, mediaType: .tv, title: "Breaking Bad", minRating: 7, list: .topRated
        ))
    }

    @Test("a list word in the title does not ask for a list", arguments: [
        ("shows like Popular Mechanics for Kids", "Popular Mechanics for Kids"),
        ("shows like popular mechanics for kids", "popular mechanics for kids"),
        ("movies like Popular", "Popular"),
        ("movies like Coming Soon", "Coming Soon"),
        ("movies like coming soon", "coming soon"),
        ("movies like Love Coming Soon", "Love Coming Soon"),
        ("I loved Popular Mechanics, any shows like it?", "Popular Mechanics"),
        ("Popular Mechanics but funnier", "Popular Mechanics")
    ])
    func listWordInTitle(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
        #expect(plan?.list == nil)
    }

    @Test("a list word is kept beside a date or genre", arguments: [
        ("popular movies like Heat from the 90s", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Heat", date: .decade(1990), list: .popular
        )),
        ("movies like Heat that are popular from the 90s", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Heat", date: .decade(1990), list: .popular
        )),
        ("movies like Heat from the 90s that are popular", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Heat", date: .decade(1990), list: .popular
        )),
        ("upcoming horror movies like It", SearchPlan(
            intent: .similar, mediaType: .movie, title: "It", genres: ["Horror"], list: .upcoming
        )),
        ("popular comedies like Superbad", SearchPlan(
            intent: .similar, title: "Superbad", genres: ["Comedy"], list: .popular
        ))
    ])
    func listWordWithFilter(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("there is no plan when a list word is denied, or is in words that are not understood", arguments: [
        "movies like Dune that are not in cinemas", "movies like Dune that aren't in cinemas",
        "movies like Dune no longer in cinemas", "movies like Dune but not in cinemas",
        "less popular movies like Inception", "movies like Inception that were popular",
        "movies like Dune in cinemas near me", "shows like Breaking Bad trending now",
        "movies like Inception popular on Netflix", "less popular comedies like Superbad"
    ])
    func unreadListWord(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
    }

    @Test("where the earlier title was seen does not narrow what is like it", arguments: [
        "I saw Dune in theaters, any movies like it?", "I saw Dune in theaters last night, any movies like it?"
    ])
    func listWordOfEarlierTitle(_ prompt: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == "Dune")
        #expect(plan?.list == nil)
    }

    @Test("a comparison with nothing but a list word in it names no title")
    func comparisonWithoutTitle() {
        #expect(planner.confidentPlan(for: "popular but scarier")?.intent != .similar)
    }

    @Test("a model plan takes a list word from the words around the title only")
    func grounding() {
        let kids = SearchPlan(intent: .similar, mediaType: .tv, title: "Popular Mechanics for Kids")
        let inception = SearchPlan(intent: .similar, mediaType: .movie, title: "Inception")

        #expect(PromptGrounder.ground(kids, prompt: "shows like Popular Mechanics for Kids").list == nil)
        #expect(PromptGrounder.ground(inception, prompt: "popular movies like Inception").list == .popular)
        #expect(PromptGrounder.ground(inception, prompt: "less popular movies like Inception").list == nil)
    }

}
