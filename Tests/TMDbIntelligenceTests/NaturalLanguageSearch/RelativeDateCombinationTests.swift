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

    @Test("a number of years ago can be a bound", arguments: [
        ("horror movies from over 10 years ago", .yearsFromNow(start: nil, end: -11)),
        ("movies from more than two years ago", .yearsFromNow(start: nil, end: -3)),
        ("horror movies from less than five years ago", .lastNYears(5)),
        ("movies from under 3 years ago", .lastNYears(3))
    ] as [(String, SearchPlan.RelativeDate)])
    func boundYearsAgo(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(parse(prompt) == date)
    }

    @Test("a range between two years counted from now has both ends", arguments: [
        ("horror movies from 5 years ago to this year", .lastNYears(5)),
        ("horror movies from two years ago to last year", .yearsFromNow(start: -2, end: -1)),
        ("movies between last year and next year", .yearsFromNow(start: -1, end: 1)),
        ("movies from 10 years ago until 5 years ago", .yearsFromNow(start: -10, end: -5))
    ] as [(String, SearchPlan.RelativeDate)])
    func rangeAroundNow(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(parse(prompt) == date)
    }

    /// No date holds a named year and one counted from now, so the range stays open.
    @Test("a range from a named year to one counted from now has no end", arguments: [
        ("movies from 2010 to this year", 2010, false), ("horror movies from the 90s until this year", 1990, false),
        ("horror movies after the 90s until this year", 2000, false), ("movies from 2010 to last year", 2010, true),
        ("movies from 2010 to next year", 2010, true), ("movies from 2010 to 5 years ago", 2010, true)
    ])
    func rangeToNow(_ prompt: String, start: Int, isWidened: Bool) {
        #expect(parse(prompt) == .since(start))
        #expect(RelativeDateParser.widensRange(SearchPlanLexicon.normalize(prompt)) == isWidened)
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

    @Test("a date that names no year is not half read")
    func unread() {
        #expect(planner.confidentPlan(for: "horror movies from a few years ago") == nil)
    }

    @Test("a year counted from now is not part of the title after \"like\"", arguments: [
        ("movies like Heat from next year", .yearsFromNow(start: 1, end: 1)),
        ("movies like Heat next year", .yearsFromNow(start: 1, end: 1)),
        ("movies like Heat from two years ago", .yearsFromNow(start: -2, end: -2)),
        ("something like Heat from over 10 years ago", .yearsFromNow(start: nil, end: -11))
    ] as [(String, SearchPlan.RelativeDate)])
    func afterTitle(_ prompt: String, date: SearchPlan.RelativeDate) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == "Heat")
        #expect(plan?.date == date)
    }

    @Test("a range that had to be widened is reported")
    func widenedRange() async throws {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.movieGenresResult = [NLSFixture.genre(id: 27, name: "Horror")]
        let prompt = "horror movies from 2010 to last year"
        let plan = try #require(planner.confidentPlan(for: prompt))

        let result = try await SearchPlanExecutor(dataSource: dataSource).execute(plan, prompt: prompt)

        #expect(result.movies.map(\.id) == [1])
        #expect(result.degradations == [.relaxedConstraints])
    }

}
