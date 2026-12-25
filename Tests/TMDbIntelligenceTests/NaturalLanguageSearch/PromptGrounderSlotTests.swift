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
        (SearchPlan(intent: .similar, title: "That '70s Show"), "something along the lines of That '70s Show")
    ])
    func yearInTitle(_ raw: SearchPlan, prompt: String) {
        #expect(PromptGrounder.ground(raw, prompt: prompt).date == nil)
    }

    @Test("takes a maximum runtime from the prompt, not from the model", arguments: [
        ("scary movies", nil),
        ("horror movies under 90 minutes", 90),
        ("action movies under two hours", 120),
        ("popular movies over 2 hours", nil)
    ] as [(String, Int?)])
    func runtime(_ prompt: String, expected: Int?) {
        let raw = SearchPlan(intent: .browse, runtimeMaxMinutes: 150)

        #expect(PromptGrounder.ground(raw, prompt: prompt).runtimeMaxMinutes == expected)
    }

    @Test("takes a minimum rating from the prompt, not from the model", arguments: [
        ("scary movies", nil),
        ("highly rated documentaries", 7.0),
        ("well reviewed thrillers", 6.5)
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

    @Test("takes the years from the prompt, whatever date the model gave", arguments: [
        ("horror movies from the 80s", .decade(1980)),
        ("best thrillers of 2020", .exactYear(2020)),
        ("horror movies since 2010", .since(2010)),
        ("horror movies before 1980", .upTo(1979)),
        ("sci-fi movies from 1990 to 1999", .between(start: 1990, end: 1999)),
        ("recent thrillers", .recent),
        ("horror movies from this year", .thisYear),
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

}
