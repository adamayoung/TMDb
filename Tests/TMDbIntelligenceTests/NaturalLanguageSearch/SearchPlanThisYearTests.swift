//
//  SearchPlanThisYearTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDbIntelligence

@Suite("Natural-language search plans for this year")
struct SearchPlanThisYearTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a name ends where this year starts", arguments: [
        "Tom Hanks movies this year", "Tom Hanks movies this year?", "movies with Tom Hanks this year",
        "movies starring Tom Hanks this year", "this year's Tom Hanks movies", "This year’s Tom Hanks movies",
        "This Year's Tom Hanks Movies"
    ])
    func byPerson(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .byPerson, people: ["Tom Hanks"], date: .thisYear))
    }

    @Test("last year in front of a name is not part of it")
    func lastYearBeforeName() {
        #expect(planner.confidentPlan(for: "last year's Tom Hanks movies")
            == SearchPlan(intent: .byPerson, people: ["Tom Hanks"], date: .lastYear))
    }

    @Test("words that ask can come before this year's", arguments: [
        "show me this year's Tom Hanks movies", "Show me last year's Tom Hanks movies"
    ])
    func request(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.people == ["Tom Hanks"])
        #expect(planner.confidentPlan(for: prompt)?.date != nil)
    }

    @Test("a name in small letters ends where this year starts", arguments: [
        "tom hanks movies this year", "this year's tom hanks movies"
    ])
    func tentative(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
        #expect(planner.tentativePlan(for: prompt)
            == SearchPlan(intent: .byPerson, people: ["tom hanks"], date: .thisYear))
    }

    @Test("a nationality can stand beside this year", arguments: [
        "French movies this year", "this year's French movies"
    ])
    func origin(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .browse, originalLanguage: "fr", date: .thisYear))
    }

    @Test("a genre can stand beside this year", arguments: ["horror movies this year", "this year's horror movies"])
    func genre(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .browse, genres: ["Horror"], date: .thisYear))
    }

    @Test("a title ends where a closing this year starts", arguments: [
        "movies like Heat this year", "movies like Heat this year?"
    ])
    func similar(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .similar, mediaType: .movie, title: "Heat", date: .thisYear))
    }

    @Test("a list word, a title and this year each have their place", arguments: [
        "popular movies like Heat this year", "this year's popular movies like Heat",
        "movies like Heat that are popular this year"
    ])
    func similarWithListWord(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .similar, mediaType: .movie, title: "Heat", date: .thisYear, list: .popular))
    }

    @Test("a list that is about now stays a list", arguments: [
        ("this year's upcoming movies", SearchPlan.ListKind.upcoming),
        ("upcoming movies this year", .upcoming),
        ("this year's trending movies", .trending),
        ("trending movies this year", .trending)
    ])
    func list(_ prompt: String, kind: SearchPlan.ListKind) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .list, mediaType: .movie, list: kind))
    }

    @Test("a title that opens with this year's is searched for as a title")
    func opensTitle() {
        let title = "This Year's Love"

        #expect(planner.confidentPlan(for: title) == SearchPlan(intent: .find, title: title))
        #expect(planner.confidentPlan(for: "cast of \(title)") == SearchPlan(intent: .castOf, title: title))
        #expect(planner.confidentPlan(for: "movies like \(title)")
            == SearchPlan(intent: .similar, mediaType: .movie, title: title))
    }

    @Test("a title that ends in a capitalised this year keeps it")
    func endsTitle() {
        #expect(planner.confidentPlan(for: "cast of Maybe This Year")
            == SearchPlan(intent: .castOf, title: "Maybe This Year"))
    }

    @Test("a year is enough to ask for by itself", arguments: ["this year's movies", "movies this year"])
    func onlyThisYear(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .browse, mediaType: .movie, date: .thisYear))
    }

    @Test("the best of a year are its highly rated films", arguments: [
        ("this year's best movies", SearchPlan.RelativeDate.thisYear), ("This Year's Best movies", .thisYear),
        ("show me this year's best movies", .thisYear), ("Last Year's Best Movies", .lastYear)
    ])
    func bestOfYear(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .browse, mediaType: .movie, date: date, minRating: 7))
    }

}
