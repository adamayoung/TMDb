//
//  RelativeDateParsingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Dates that are not one year or one decade. Each prompt is one whose date was
/// read as a single year, or not at all, against the live API on 2026-12-25.
///
@Suite("RelativeDateParser ranges and open-ended dates")
struct RelativeDateParsingTests {

    private func parse(_ prompt: String) -> SearchPlan.RelativeDate? {
        RelativeDateParser.parse(SearchPlanLexicon.normalize(prompt))
    }

    @Test("a date with nothing after it runs to the present", arguments: [
        ("popular movies since 2020", 2020),
        ("popular movies from 2010 onwards", 2010),
        ("Tom Hanks movies 2015 or later", 2015),
        ("popular movies released after 2015", 2016),
        ("movies newer than 2010", 2011),
        ("popular movies after the 90s", 2000),
        ("top rated movies since the 90s", 1990),
        ("popular movies post-2000", 2001)
    ])
    func since(_ prompt: String, year: Int) {
        #expect(parse(prompt) == .since(year))
    }

    @Test("a date with nothing before it runs from the beginning", arguments: [
        ("popular movies before 1980", 1979),
        ("popular movies older than 1970", 1969),
        ("popular movies prior to 1960", 1959),
        ("popular movies until 1990", 1990),
        ("popular movies up to 2010", 2010),
        ("Tom Hanks movies 1999 or earlier", 1999),
        ("popular movies before the 90s", 1989),
        ("popular movies until the 90s", 1999),
        ("popular movies pre-1950", 1949)
    ])
    func upTo(_ prompt: String, year: Int) {
        #expect(parse(prompt) == .upTo(year))
    }

    @Test("two dates make a range however they are joined", arguments: [
        ("popular movies from 2010 to 2015", 2010, 2015),
        ("popular movies 2010-2015", 2010, 2015),
        ("popular movies from 1994 through 1999", 1994, 1999),
        ("popular movies between 1995 and 1990", 1990, 1995),
        ("popular movies of the 80s and 90s", 1980, 1999),
        ("popular movies from the 80s to the 2000s", 1980, 2009),
        ("popular movies and shows between 2010 and 2015", 2010, 2015)
    ])
    func range(_ prompt: String, start: Int, end: Int) {
        #expect(parse(prompt) == .between(start: start, end: end))
    }

    @Test("part of a decade is a range within it", arguments: [
        ("highly rated movies from the early 2000s", 2000, 2003),
        ("popular movies from the mid 90s", 1994, 1996),
        ("popular movies from the late 90s", 1997, 1999),
        ("popular mid-80s movies", 1984, 1986)
    ])
    func partOfDecade(_ prompt: String, start: Int, end: Int) {
        #expect(parse(prompt) == .between(start: start, end: end))
    }

    @Test("a decade can be spelled out or written with an apostrophe", arguments: [
        ("popular movies in the eighties", 1980),
        ("Tom Hanks movies from the nineties", 1990),
        ("popular 80's movies", 1980),
        ("popular movies from the 1990's", 1990),
        ("popular movies of the noughties", 2000)
    ])
    func decadeForms(_ prompt: String, decade: Int) {
        #expect(parse(prompt) == .decade(decade))
    }

    @Test("a count of years can be a word, and \"past\" means \"last\"", arguments: [
        ("popular movies from the past 3 years", 3),
        ("top rated movies from the last five years", 5),
        ("popular movies from the last ten years", 10),
        ("popular movies from the last decade", 10),
        ("popular movies of the past decade", 10)
    ])
    func lastYears(_ prompt: String, years: Int) {
        #expect(parse(prompt) == .lastNYears(years))
    }

    @Test("the year before this one", arguments: [
        "horror movies from last year", "popular movies last year", "popular movies from the past year",
        "popular movies over the last year", "last year's horror movies", "last year’s best films",
        "movies last year with Tom Hanks", "popular movies last year in English", "recent movies from last year",
        "the last year of Tom Hanks movies", "the past year in horror"
    ])
    func lastYear(_ prompt: String) {
        #expect(parse(prompt) == .lastYear)
    }

    @Test("this year, also as a possessive", arguments: [
        "popular movies this year", "movies from this year", "popular movies since this year",
        "this year's popular movies", "This year’s popular movies", "this year's most popular",
        "this year's horror movies", "what are this year's biggest hits", "this year's biggest hits"
    ])
    func thisYear(_ prompt: String) {
        #expect(parse(prompt) == .thisYear)
    }

    @Test("a few years is three and a couple is two", arguments: [
        ("popular movies from the last few years", 3),
        ("horror movies from the past few years", 3),
        ("popular movies from the last couple of years", 2),
        ("popular movies from the past couple years", 2),
        ("popular movies from the last couple of decades", 20)
    ])
    func vagueCount(_ prompt: String, years: Int) {
        #expect(parse(prompt) == .lastNYears(years))
    }

    @Test("since last year is last year and this one", arguments: [
        "popular movies since last year", "popular movies since the past year"
    ])
    func sinceLastYear(_ prompt: String) {
        #expect(parse(prompt) == .lastNYears(1))
    }

    @Test("the years around a recent period are counted from the current one", arguments: [
        ("popular movies before this year", nil, -1),
        ("Tom Hanks movies prior to this year", nil, -1),
        ("popular movies until last year", nil, -1),
        ("popular movies up to the last year", nil, -1),
        ("popular movies before last year", nil, -2),
        ("popular movies before the past year", nil, -2),
        ("Tom Hanks movies until this year", nil, 0),
        ("popular movies before the last few years", nil, -4),
        ("horror movies older than the last couple of years", nil, -3),
        ("popular movies before the last 5 years", nil, -6),
        ("popular movies until the last 5 years", nil, -6),
        ("popular movies after this year", 1, nil),
        ("popular movies after the last 5 years", 1, nil)
    ] as [(String, Int?, Int?)])
    func aroundRecentYears(_ prompt: String, start: Int?, end: Int?) {
        #expect(parse(prompt) == .yearsFromNow(start: start, end: end))
    }

    @Test("after last year is this year")
    func afterLastYear() {
        #expect(parse("popular movies after last year") == .thisYear)
    }

    @Test("a comparison with no or not in front means the opposite", arguments: [
        ("horror movies no older than last year", SearchPlan.RelativeDate.lastNYears(1)),
        ("horror movies no older than the last 5 years", .lastNYears(5)),
        ("popular movies no later than this year", .yearsFromNow(start: nil, end: 0)),
        ("popular movies not after last year", .yearsFromNow(start: nil, end: -1)),
        ("popular movies no older than 2010", .since(2010)),
        ("popular movies no later than 2010", .upTo(2010)),
        ("popular movies not before the 90s", .since(1990)),
        ("Dr. No before 1970", .upTo(1969))
    ])
    func negated(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(parse(prompt) == date)
    }

    @Test("an open end does not hide where the range starts", arguments: [
        ("popular movies from last year until this year", SearchPlan.RelativeDate.lastNYears(1)),
        ("popular movies from last year to this year", .lastNYears(1)),
        ("popular movies after 2010 but before the last 5 years", .since(2011))
    ])
    func twoDates(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(parse(prompt) == date)
    }

    @Test("words that only look like a date are not one", arguments: [
        "After Hours", "Before Sunrise", "Since You Went Away", "The Roaring Twenties",
        "Up to No Good", "Last Christmas", "The Past", "Last Year at Marienbad", "The Last Year of Darkness",
        "This Year's Love", "popular movies last month"
    ])
    func notADate(_ prompt: String) {
        #expect(parse(prompt) == nil)
    }

}

@Suite("RuntimeRatingParser durations")
struct RuntimeDurationParsingTests {

    @Test("a runtime ceiling in its everyday forms", arguments: [
        ("popular movies under 2 hrs", 120),
        ("popular movies under 90 min", 90),
        ("popular movies under 90 mins", 90),
        ("popular movies 90 minutes or less", 90),
        ("popular movies max 2 hrs", 120),
        ("popular movies under an hour and a half", 90),
        ("popular movies under two and a half hours", 150),
        ("popular movies under 2 hours 30 minutes", 150),
        ("popular movies under 1 hour and 45 minutes", 105),
        ("popular movies under 1.5 hours", 90),
        ("Tom Hanks movies shorter than 2 hours", 120),
        ("Tom Hanks movies less than 100 minutes", 100)
    ])
    func ceiling(_ prompt: String, minutes: Int) {
        #expect(RuntimeRatingParser.runtime(SearchPlanLexicon.normalize(prompt)).max == minutes)
    }

}

@Suite("Filtered lists")
struct FilteredListTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a list with any date the parser reads is filtered by it", arguments: [
        ("popular movies from the last 5 years", SearchPlan.RelativeDate.lastNYears(5)),
        ("top rated movies from the last ten years", .lastNYears(10)),
        ("popular movies in the eighties", .decade(1980)),
        ("popular 80's movies", .decade(1980)),
        ("popular movies before 1980", .upTo(1979)),
        ("top rated movies since 2020", .since(2020)),
        ("popular tv shows from 2010 to 2015", .between(start: 2010, end: 2015)),
        ("trending movies since 2020", .since(2020)),
        ("popular movies from last year", .lastYear),
        ("last year's top rated movies", .lastYear),
        ("trending movies last year", .lastYear),
        ("this year's popular movies", .thisYear),
        ("This year’s most popular movies", .thisYear),
        ("this year's top rated movies", .thisYear),
        ("popular movies before this year", .yearsFromNow(start: nil, end: -1)),
        ("popular movies before last year", .yearsFromNow(start: nil, end: -2)),
        ("popular movies before the last few years", .yearsFromNow(start: nil, end: -4)),
        ("trending movies before this year", .yearsFromNow(start: nil, end: -1)),
        ("upcoming movies after this year", .yearsFromNow(start: 1, end: nil)),
        ("top rated shows from the last few years", .lastNYears(3)),
        ("popular movies from the last couple of years", .lastNYears(2))
    ])
    func dated(_ prompt: String, date: SearchPlan.RelativeDate) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .browse)
        #expect(plan?.date == date)
    }

    @Test("a list about the present is not filtered by a date that ends with it", arguments: [
        ("upcoming movies through this year", SearchPlan.ListKind.upcoming),
        ("trending movies until this year", .trending)
    ])
    func presentList(_ prompt: String, list: SearchPlan.ListKind) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .list)
        #expect(plan?.list == list)
    }

    @Test("a list with a runtime the parser reads is filtered by it")
    func timed() {
        let plan = planner.confidentPlan(for: "popular movies under 2 hrs")

        #expect(plan?.intent == .browse)
        #expect(plan?.runtimeMaxMinutes == 120)
    }

    @Test("a list with a date the parser cannot read is left to the fallback")
    func unreadableDate() {
        #expect(planner.confidentPlan(for: "popular classic movies") == nil)
    }

    @Test("a by-person prompt keeps an open-ended date")
    func byPersonOpenEnded() {
        #expect(planner.confidentPlan(for: "Tom Hanks movies since 2015")?.date == .since(2015))
        #expect(planner.confidentPlan(for: "Tom Hanks movies until 1990")?.date == .upTo(1990))
        #expect(planner.confidentPlan(for: "Tom Hanks movies from 1994 to 1999")?.date
            == .between(start: 1994, end: 1999))
    }

    @Test("a by-person prompt can ask for last year", arguments: [
        "Tom Hanks movies from last year", "Tom Hanks movies last year", "movies with Tom Hanks last year",
        "movies with Tom Hanks from the past year"
    ])
    func byPersonLastYear(_ prompt: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == ["Tom Hanks"])
        #expect(plan?.date == .lastYear)
    }

    @Test("a by-person prompt can ask for the years before this one", arguments: [
        ("Tom Hanks movies before this year", -1), ("Tom Hanks movies before last year", -2),
        ("movies with Tom Hanks until last year", -1)
    ])
    func byPersonBeforeThisYear(_ prompt: String, end: Int) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["Tom Hanks"],
            date: .yearsFromNow(start: nil, end: end)
        ))
    }

    @Test("a similar prompt keeps last year and the last few years out of the title", arguments: [
        ("movies like Heat from last year", SearchPlan.RelativeDate.lastYear),
        ("movies like Heat from the last few years", .lastNYears(3)),
        ("movies like Heat from the last couple of years", .lastNYears(2)),
        ("movies like Heat last year", .lastYear),
        ("movies like Heat last year?", .lastYear),
        ("movies like Heat over the past year", .lastYear),
        ("movies like Heat over the last few years", .lastNYears(3)),
        ("movies like Heat before this year", .yearsFromNow(start: nil, end: -1))
    ])
    func similarLastYears(_ prompt: String, date: SearchPlan.RelativeDate) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == "Heat")
        #expect(plan?.date == date)
    }

    @Test("a title that opens with last year is searched for as a title", arguments: [
        "Last Year at Marienbad", "The Last Year of Darkness"
    ])
    func lastYearInTitle(_ title: String) {
        #expect(planner.confidentPlan(for: title) == SearchPlan(intent: .find, title: title))
        #expect(planner.confidentPlan(for: "cast of \(title)") == SearchPlan(intent: .castOf, title: title))
        #expect(planner.confidentPlan(for: "movies like \(title)") == SearchPlan(
            intent: .similar,
            mediaType: .movie,
            title: title
        ))
    }

    @Test("a title that ends in a capitalised last year keeps it")
    func lastYearEndsTitle() {
        #expect(planner.confidentPlan(for: "cast of My Last Year") == SearchPlan(
            intent: .castOf,
            title: "My Last Year"
        ))
    }

    @Test("a title that opens with a count of years is still searched for")
    func countOfYearsInTitle() {
        #expect(planner.confidentPlan(for: "The Last 10 Years") == SearchPlan(
            intent: .find,
            title: "The Last 10 Years"
        ))
    }

    @Test("last year is enough to ask for by itself", arguments: [
        "Last year's movies", "movies from last year", "movies from the past year"
    ])
    func onlyLastYear(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)
            == SearchPlan(intent: .browse, mediaType: .movie, date: .lastYear))
    }

    @Test("a date that cannot be read is not left out quietly")
    func unreadDate() {
        #expect(planner.confidentPlan(for: "last year in film") == nil)
    }

    @Test("a name after a lead ends where a date or runtime starts", arguments: [
        ("movies with Tom Hanks 2010-2015", "Tom Hanks"),
        ("movies with Tom Hanks less than 100 minutes", "Tom Hanks"),
        ("movies with Tom Hanks up to 2010", "Tom Hanks"),
        ("movies with Tom Hanks until 1990", "Tom Hanks"),
        ("movies with Jo In-sung", "Jo In-sung"),
        ("movies with Markie Post", "Markie Post")
    ])
    func nameBeforeSlots(_ prompt: String, name: String) {
        #expect(planner.confidentPlan(for: prompt)?.people == [name])
    }

    @Test("a year in a title does not join the date after it into a range")
    func titleYearIsNotARange() {
        let plan = planner.confidentPlan(for: "who directed Blade Runner 2049 in 2017")

        #expect(plan?.title == "Blade Runner 2049")
        #expect(plan?.date == .exactYear(2017))
    }

    @Test("a similar prompt keeps an open-ended date out of the title")
    func similarOpenEnded() {
        let plan = planner.confidentPlan(for: "movies like Heat after 2010")

        #expect(plan?.title == "Heat")
        #expect(plan?.date == .since(2011))
    }

}
