//
//  RelativeDateCombinationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Years counted from the current one, beside the other parts of a prompt.
///
@Suite("Years counted from now in a combination")
struct RelativeDateCombinationTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    private func parse(_ prompt: String) -> SearchPlan.RelativeDate? {
        RelativeDateParser.parse(SearchPlanLexicon.normalize(prompt))
    }

    @Test("next year and years ago are counted from the current one", arguments: [
        ("movies coming out next year", .yearsFromNow(start: 1, end: 1)),
        ("next year's horror movies", .yearsFromNow(start: 1, end: 1)),
        ("movies before next year", .yearsFromNow(start: nil, end: 0)),
        ("movies after next year", .yearsFromNow(start: 2, end: nil)),
        ("movies from two years ago", .yearsFromNow(start: -2, end: -2)),
        ("movies from 10 years ago", .yearsFromNow(start: -10, end: -10)),
        ("movies from a year ago", .lastYear),
        ("movies since two years ago", .lastNYears(2)),
        ("movies before 5 years ago", .yearsFromNow(start: nil, end: -6))
    ] as [(String, SearchPlan.RelativeDate)])
    func aroundNow(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(parse(prompt) == date)
    }

    @Test("a range that ends this year has no end, and one that ends last year cannot be said", arguments: [
        ("movies from 2010 to this year", .since(2010)), ("horror movies from the 90s until this year", .since(1990)),
        ("movies from 2010 to last year", nil)
    ] as [(String, SearchPlan.RelativeDate?)])
    func rangeToNow(_ prompt: String, date: SearchPlan.RelativeDate?) {
        #expect(parse(prompt) == date)
    }

    @Test("every part beside such a date is kept", arguments: [
        ("Marvel movies directed by Taika Waititi before this year", SearchPlan(
            intent: .byPerson, people: ["Marvel"], crew: [.init(name: "Taika Waititi", role: "Director")],
            date: .yearsFromNow(start: nil, end: -1)
        )),
        ("horror movies no older than last year", SearchPlan(
            intent: .browse, genres: ["Horror"], date: .lastNYears(1)
        )),
        ("French thrillers from two years ago", SearchPlan(
            intent: .browse, genres: ["Thriller"], originalLanguage: "fr", date: .yearsFromNow(start: -2, end: -2)
        )),
        ("movies from next year", SearchPlan(
            intent: .browse, mediaType: .movie, date: .yearsFromNow(start: 1, end: 1)
        )),
        ("next year's Tom Hanks movies", SearchPlan(
            intent: .byPerson, people: ["Tom Hanks"], date: .yearsFromNow(start: 1, end: 1)
        )),
        ("Korean movies not after 2010", SearchPlan(intent: .browse, originalLanguage: "ko", date: .upTo(2010))),
        ("movies like Heat before last year", SearchPlan(
            intent: .similar, mediaType: .movie, title: "Heat", date: .yearsFromNow(start: nil, end: -2)
        ))
    ])
    func combination(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("a date that cannot be said is not half read", arguments: [
        "horror movies from 2010 to last year", "horror movies from a few years ago"
    ])
    func unread(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
    }

}
