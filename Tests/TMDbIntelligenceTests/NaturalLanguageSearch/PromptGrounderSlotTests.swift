//
//  PromptGrounderSlotTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("PromptGrounder dates, runtimes and ratings")
struct PromptGrounderSlotTests {

    @Test("drops a date when the prompt has no word about time", arguments: [
        "tom hanks movies", "romantic comedies", "scary movies", "películas con Antonio Banderas"
    ])
    func inventedDate(_ prompt: String) {
        let raw = SearchPlan(intent: .browse, date: .thisYear)

        #expect(PromptGrounder.ground(raw, prompt: prompt).date == nil)
    }

    @Test("does not read a date from the title a question is about", arguments: [
        (SearchPlan(intent: .crewRole, title: "Blade Runner 2049", crewRole: "Director"), "who shot Blade Runner 2049"),
        (SearchPlan(intent: .castOf, title: "1917"), "anyone famous in 1917?"),
        (SearchPlan(intent: .find, title: "Last Year at Marienbad"), "Last Year at Marienbad"),
        (SearchPlan(intent: .castOf, title: "Last Year at Marienbad"), "anyone famous in Last Year at Marienbad?"),
        (SearchPlan(intent: .similar, title: "That '70s Show"), "something along the lines of That '70s Show")
    ])
    func yearInTitle(_ raw: SearchPlan, prompt: String) {
        #expect(PromptGrounder.ground(raw, prompt: prompt).date == nil)
    }

    @Test("a genre or mood hides titles like another one only when the prompt has it", arguments: [
        ("popular movies like Inception", [], nil),
        ("something like Funny Girl", [], nil),
        ("popular sci-fi movies like Inception", ["Science Fiction"], nil),
        ("popular scary movies like Inception", [], "scary")
    ] as [(String, [String], String?)])
    func similarGenre(_ prompt: String, genres: [String], moodTerm: String?) {
        let raw = SearchPlan(
            intent: .similar,
            title: prompt.contains("Inception") ? "Inception" : "Funny Girl",
            genres: ["Science Fiction"],
            moodTerm: "scary"
        )

        let grounded = PromptGrounder.ground(raw, prompt: prompt)

        #expect(grounded.genres == genres)
        #expect(grounded.moodTerm == moodTerm)
    }

    @Test("a genre or mood narrows a list only when the prompt has it", arguments: [
        ("what is trending", [], nil), ("what scary drama is trending", ["Drama"], "scary")
    ] as [(String, [String], String?)])
    func listGenre(_ prompt: String, genres: [String], moodTerm: String?) {
        let raw = SearchPlan(intent: .list, genres: ["Drama"], moodTerm: "scary", list: .trending)

        let grounded = PromptGrounder.ground(raw, prompt: prompt)

        #expect(grounded.genres == genres)
        #expect(grounded.moodTerm == moodTerm)
    }

    @Test("takes a maximum runtime from the prompt, not from the model", arguments: [
        ("scary movies", nil),
        ("horror movies under 90 minutes", 90),
        ("action movies under two hours", 120),
        ("comedies 90 minutes or less", 90),
        ("thrillers two and a half hours max", 150),
        ("horror movies max 90 minutes", 90),
        ("horror movies over 150 minutes", nil),
        ("popular movies over 2 hours", nil)
    ] as [(String, Int?)])
    func runtime(_ prompt: String, expected: Int?) {
        let raw = SearchPlan(intent: .browse, runtimeMaxMinutes: 150)

        #expect(PromptGrounder.ground(raw, prompt: prompt).runtimeMaxMinutes == expected)
    }

    @Test("takes a minimum rating from the prompt, not from the model", arguments: [
        ("scary movies", nil),
        ("highly rated documentaries", 7.0),
        ("well reviewed thrillers", 6.5),
        ("horror movies rated above 8", 8)
    ] as [(String, Double?)])
    func rating(_ prompt: String, expected: Double?) {
        let raw = SearchPlan(intent: .browse, minRating: 9)

        #expect(PromptGrounder.ground(raw, prompt: prompt).minRating == expected)
    }

    @Test("treats a crew role or mood with nothing in it as absent", arguments: ["", " "])
    func blankText(_ blank: String) {
        let raw = SearchPlan(intent: .byPerson, people: ["Tom Hanks"], crewRole: blank, moodTerm: blank)

        let grounded = PromptGrounder.ground(raw, prompt: "tom hanks movies")

        #expect(grounded.crewRole == nil)
        #expect(grounded.moodTerm == nil)
    }

    @Test("the model's director for \"movies by\" is only implied", arguments: [
        ("horror movies by Stephen King", true), ("horror movies directed by Stephen King", false)
    ])
    func impliedCrewRole(_ prompt: String, isImplied: Bool) {
        let raw = SearchPlan(intent: .byPerson, people: ["Stephen King"], crewRole: "Director", genres: ["Horror"])

        #expect(PromptGrounder.ground(raw, prompt: prompt).isCrewRoleImplied == isImplied)
    }

    @Test("takes the years from the prompt, whatever date the model gave", arguments: [
        ("horror movies from the 80s", .decade(1980)),
        ("best thrillers of 2020", .exactYear(2020)),
        ("horror movies since 2010", .since(2010)),
        ("horror movies before 1980", .upTo(1979)),
        ("sci-fi movies from 1990 to 1999", .between(start: 1990, end: 1999)),
        ("recent thrillers", .recent),
        ("horror movies from this year", .thisYear),
        ("horror movies from last year", .lastYear),
        ("horror movies before this year", .yearsFromNow(start: nil, end: -1)),
        ("horror movies from the last few years", .lastNYears(3)),
        ("thrillers from the last five years", .lastNYears(5))
    ] as [(String, SearchPlan.RelativeDate)])
    func dateInPrompt(_ prompt: String, expected: SearchPlan.RelativeDate) {
        for invented in [nil, .thisYear, .lastNYears(10)] as [SearchPlan.RelativeDate?] {
            let raw = SearchPlan(intent: .browse, date: invented)

            #expect(PromptGrounder.ground(raw, prompt: prompt).date == expected)
        }
    }

    @Test("reads a year that stands next to the title")
    func yearBesideTitle() {
        let raw = SearchPlan(intent: .crewRole, title: "Dune", crewRole: "Director", date: .thisYear)

        let grounded = PromptGrounder.ground(raw, prompt: "Dune from 1984, who was its director")

        #expect(grounded.title == "Dune")
        #expect(grounded.date == .exactYear(1984))
    }

    @Test("reads a date when the model repeats the whole prompt as the title")
    func promptAsTitle() {
        let prompt = "horror movies from the 80s"
        let raw = SearchPlan(intent: .browse, title: prompt, date: .thisYear)

        #expect(PromptGrounder.ground(raw, prompt: prompt).date == .decade(1980))
    }

    @Test("keeps the model's rating when the prompt gives that number", arguments: [
        ("thrillers with at least 8 stars", 8.0, 8.0),
        ("movies like Apollo 13", 7.0, nil)
    ] as [(String, Double, Double?)])
    func ratingInPrompt(_ prompt: String, generated: Double, expected: Double?) {
        let raw = SearchPlan(intent: .browse, minRating: generated)

        #expect(PromptGrounder.ground(raw, prompt: prompt).minRating == expected)
    }

    @Test("does not read a date from a title to leave out", arguments: [
        ("war movies except 1917", "1917"),
        ("sci-fi movies but not Blade Runner 2049", "Blade Runner 2049")
    ])
    func yearInExcludedTitle(_ prompt: String, title: String) {
        let raw = SearchPlan(intent: .browse, excludeTitles: [title], date: .thisYear)

        #expect(PromptGrounder.ground(raw, prompt: prompt).date == nil)
    }

    @Test("does not read a date from a title in a list request")
    func yearInTitleOfBrowsePlan() {
        let raw = SearchPlan(intent: .browse, title: "2012", moodTerm: "scary", date: .lastNYears(5))

        #expect(PromptGrounder.ground(raw, prompt: "scary movies such as 2012").date == nil)
    }

    @Test("takes the list for a person's films from the prompt, not from the model", arguments: [
        ("films Tom Hanks has been in", SearchPlan.ListKind?.none),
        ("popular films Tom Hanks has been in", .popular)
    ])
    func listOnPersonPlan(_ prompt: String, list: SearchPlan.ListKind?) {
        let raw = SearchPlan(intent: .byPerson, people: ["Tom Hanks"], list: .upcoming)
        #expect(PromptGrounder.ground(raw, prompt: prompt).list == list)
    }

    @Test("drops a title the model repeated from a list prompt that has none", arguments: [
        ("Best movies", String?.none), ("popular horror movies", nil), ("Popular Mechanics", "Popular Mechanics")
    ])
    func titleOnListPlan(_ prompt: String, title: String?) {
        let raw = SearchPlan(intent: .list, title: prompt, list: .popular)
        #expect(PromptGrounder.ground(raw, prompt: prompt).title == title)
    }

    @Test("keeps the model's list on a list plan")
    func listOnListPlan() {
        let raw = SearchPlan(intent: .list, list: .topRated)
        #expect(PromptGrounder.ground(raw, prompt: "best movies").list == .topRated)
    }

}
