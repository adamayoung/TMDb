//
//  SearchPlanListWordTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts in which a word such as "popular" is only part of what is asked.
///
@Suite("List words with a person or in a title")
struct SearchPlanListWordTests {

    private func plan(_ prompt: String) -> SearchPlan? {
        NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: MockPersonNameExtractor(),
            languageDetector: MockPromptLanguageDetector()
        ).confidentPlan(for: prompt)
    }

    // MARK: - People

    @Test("a list word with a person asks for that person's films", arguments: [
        ("popular movies with Tom Hanks", SearchPlan.ListKind.popular),
        ("popular movies with tom hanks", .popular),
        ("Most popular Tom Hanks movies", .popular),
        ("what are the most popular movies with Tom Hanks?", .popular),
        ("show me popular Tom Hanks movies", .popular),
        ("highly rated Tom Hanks movies", .topRated),
        ("Top-rated Tom Hanks movies", .topRated),
        ("movies starring Tom Hanks which are highly rated", .topRated),
        ("Tom Hanks movies that are popular", .popular),
        ("Tom Hanks movies trending right now", .trending),
        ("upcoming movies starring Tom Hanks", .upcoming),
        ("upcoming Tom Hanks movies this year", .upcoming),
        ("Tom Hanks movies in cinemas", .nowPlaying),
        ("new releases with Tom Hanks", .nowPlaying),
        ("popular movies from the 90s with Tom Hanks", .popular),
        ("movies in cinemas with Tom Hanks", .nowPlaying)
    ])
    func personWithListWord(_ prompt: String, kind: SearchPlan.ListKind) {
        let plan = plan(prompt)
        #expect(plan?.intent == .byPerson)
        #expect(plan?.people.map { $0.lowercased() } == ["tom hanks"])
        #expect(plan?.list == kind)
    }

    @Test("a rating word sets the same floor with a person as with a date")
    func ratingFloor() {
        #expect(plan("highly rated Tom Hanks movies")?.minRating == 7)
        #expect(plan("movies starring Tom Hanks which are highly rated")?.minRating == 7)
        #expect(plan("popular movies with Tom Hanks")?.minRating == nil)
    }

    @Test("a person keeps the date, the media type and the crew role beside a list word")
    func otherSlots() {
        let dated = plan("popular Tom Hanks movies from the 90s")
        #expect(dated?.people == ["Tom Hanks"])
        #expect(dated?.date == .decade(1990))
        #expect(plan("upcoming Tom Hanks movies this year")?.date == .thisYear)
        #expect(plan("popular shows with Pedro Pascal")?.mediaType == .tv)
        #expect(plan("top rated movies by Steven Spielberg")?.crewRole == "Director")
    }

    @Test("a person keeps last year beside a list word", arguments: [
        "popular Tom Hanks movies from last year", "popular Tom Hanks movies last year",
        "last year's popular Tom Hanks movies", "popular movies from last year with Tom Hanks",
        "movies with Tom Hanks that were popular last year", "Tom Hanks movies popular last year"
    ])
    func lastYear(_ prompt: String) {
        #expect(plan(prompt)?.intent == .byPerson)
        #expect(plan(prompt)?.people == ["Tom Hanks"])
        #expect(plan(prompt)?.date == .lastYear)
        #expect(plan(prompt)?.list == .popular)
    }

    @Test("a list for last year with nobody named is still a filtered list", arguments: [
        "popular movies last year", "last year's most popular movies", "movies that were popular last year",
        "what movies were popular last year?", "what was popular last year", "most popular movies of the past year"
    ])
    func lastYearList(_ prompt: String) {
        #expect(plan(prompt)?.people.isEmpty == true)
        #expect(plan(prompt)?.title == nil)
        #expect(plan(prompt)?.date == .lastYear)
    }

    @Test("a person's films with no list word carry no list")
    func noListWord() {
        #expect(plan("movies with Tom Hanks")?.list == nil)
    }

    @Test("a name that ends in a word such as day or time is kept whole", arguments: [
        ("popular movies with Doris Day", "Doris Day"), ("popular movies with doris day", "doris day"),
        ("Charlie Day movies that are the most popular", "Charlie Day")
    ])
    func surnameLikeConnective(_ prompt: String, name: String) {
        #expect(plan(prompt)?.people == [name])
    }

    @Test("a list word does not hide a question about a filmography")
    func filmography() {
        let people = MockPersonNameExtractor()
        people.result = ["Tom Hanks"]
        let plan = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: people,
            languageDetector: MockPromptLanguageDetector()
        ).confidentPlan(for: "popular movies Tom Hanks has been in")

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == ["Tom Hanks"])
        #expect(plan?.list == .popular)
    }

    @Test("a person's series can be asked for by what airs today")
    func airingTodayWithPerson() {
        #expect(plan("Pedro Pascal shows airing today")?.people == ["Pedro Pascal"])
        #expect(plan("Pedro Pascal shows airing today")?.list == .airingToday)
    }

    @Test("upcoming wins over in theaters")
    func upcomingInTheaters() {
        #expect(plan("upcoming Tom Hanks movies in theaters")?.list == .upcoming)
    }

    @Test("a question about a title is not a person's films because of a list word")
    func titleQuestionStaysMixed() {
        #expect(plan("cast of popular Tom Hanks movies") == nil)
    }

    // MARK: - Lists

    private static let plainLists: [(prompt: String, kind: SearchPlan.ListKind, mediaType: SearchPlan.MediaType?)] = [
        ("popular movies", .popular, SearchPlan.MediaType?.some(.movie)),
        ("Popular Movies", .popular, .movie),
        ("Popular TV Shows", .popular, .tv),
        ("popular", .popular, nil),
        ("trending", .trending, nil),
        ("🔥 trending 🔥", .trending, nil),
        ("top rated tv shows", .topRated, .tv),
        ("Top Rated TV Series", .topRated, .tv),
        ("what's trending", .trending, nil),
        ("What’s trending right now?", .trending, nil),
        ("what is popular today", .popular, nil),
        ("show me the most popular movies of all time", .popular, .movie),
        ("popular kids movies", .popular, .movie),
        ("Really popular movies", .popular, .movie),
        ("movies popular with teenagers", .popular, .movie),
        ("movies popular with Marvel fans", .popular, .movie),
        ("upcoming movies this year", .upcoming, .movie),
        ("coming soon", .upcoming, nil),
        ("new releases", .nowPlaying, nil),
        ("popular actors", .popular, .person),
        ("trending people", .trending, .person)
    ]

    /// The executor reports the word, and answers with the list.
    @Test("a word nobody is called stays in the plan of a list", arguments: [
        ("popular movies with a twist", "twist"), ("popular movies with subtitles", "subtitles")
    ])
    func wordBesideList(_ prompt: String, word: String) {
        #expect(plan(prompt) == SearchPlan(intent: .byPerson, people: [word], list: .popular))
    }

    @Test("a plain list stays a list and carries no title", arguments: plainLists)
    func plainList(_ prompt: String, kind: SearchPlan.ListKind, mediaType: SearchPlan.MediaType?) {
        #expect(plan(prompt) == SearchPlan(intent: .list, mediaType: mediaType, list: kind))
    }

    @Test("people as an ordinary noun does not ask for a list of people", arguments: [
        ("popular movies people love", SearchPlan.MediaType.movie),
        ("trending shows people are watching", .tv),
        ("popular people", .person),
        ("popular movie actors", .person)
    ])
    func peopleAsNoun(_ prompt: String, mediaType: SearchPlan.MediaType) {
        #expect(plan(prompt)?.intent == .list)
        #expect(plan(prompt)?.mediaType == mediaType)
        #expect(plan(prompt)?.title == nil)
    }

    @Test("upcoming TV series keep this year, which TMDb can filter by")
    func upcomingTVSeriesThisYear() {
        #expect(plan("upcoming tv shows this year")
            == SearchPlan(intent: .list, mediaType: .tv, date: .thisYear, list: .upcoming))
    }

    @Test("this week picks the weekly trending list", arguments: [
        "Trending TV shows this week", "trending this week", "what's trending of the week", "weekly trending movies"
    ])
    func weeklyTrending(_ prompt: String) {
        #expect(plan(prompt)?.intent == .list)
        #expect(plan(prompt)?.list == .trendingThisWeek)
        #expect(plan(prompt)?.title == nil)
    }

    @Test("a week only means something to the trending list", arguments: [
        ("trending movies today", SearchPlan.ListKind.trending), ("popular movies this week", .popular)
    ])
    func noWeeklyWindow(_ prompt: String, kind: SearchPlan.ListKind) {
        #expect(plan(prompt)?.list == kind)
    }

    // MARK: - Titles

    @Test("a list word among words that ask for nothing may be a title", arguments: [
        ("Popular Mechanics for Kids", SearchPlan.ListKind.popular),
        ("popular mechanics", .popular),
        ("Trending Topics", .trending)
    ])
    func possibleTitle(_ prompt: String, kind: SearchPlan.ListKind) {
        #expect(plan(prompt) == SearchPlan(intent: .list, title: prompt, list: kind))
    }

}
