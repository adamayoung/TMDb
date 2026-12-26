//
//  SearchPlanTitleQuestionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Questions about one title: who is in it and who made it. Each prompt is one
/// that gave a wrong answer against the live API on 2026-12-25.
///
@Suite("Search plans for questions about a title")
struct SearchPlanTitleQuestionTests {

    @Test("a question can be about voices, or about what comes next")
    func voicesAndNext() {
        let planner = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: MockPersonNameExtractor(),
            languageDetector: MockPromptLanguageDetector()
        )

        #expect(planner.confidentPlan(for: "who voices in Frozen") == SearchPlan(intent: .castOf, title: "Frozen"))
        #expect(planner.confidentPlan(for: "what to watch after Breaking Bad")
            == SearchPlan(intent: .similar, title: "Breaking Bad"))
    }

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a date after the title is kept, to pick between releases", arguments: [
        ("who directed Dune in 1984", SearchPlan.Intent.crewRole, SearchPlan.RelativeDate.exactYear(1984)),
        ("who directed Suspiria from 2018", .crewRole, .exactYear(2018)),
        ("cast of Ghostbusters from 2016", .castOf, .exactYear(2016)),
        ("cast of Batman from the 60s", .castOf, .decade(1960))
    ])
    func dateAfterTitle(_ prompt: String, intent: SearchPlan.Intent, date: SearchPlan.RelativeDate) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == intent)
        #expect(plan?.date == date)
        #expect(plan?.title?.contains(where: \.isNumber) == false)
    }

    @Test("a year that is part of the title is not a date", arguments: [
        "cast of Blade Runner 2049", "who directed 1917", "cast of Dune 1984"
    ])
    func yearInTitle(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.date == nil)
    }

    @Test("\"show me\" does not ask for a TV series", arguments: [
        ("show me the cast of Dune", "Dune"),
        ("please show the cast of Gladiator", "Gladiator"),
        ("show me who's in Inception", "Inception"),
        ("can you show me who directed Titanic", "Titanic")
    ])
    func showVerb(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == title)
        #expect(plan?.mediaType == nil)
    }

    @Test("\"show\" as a noun still asks for a TV series", arguments: [
        "cast of the show Fargo", "shows like Dark", "show like Friends", "cast of the tv show Lost"
    ])
    func showNoun(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.mediaType == .tv)
    }

    @Test("\"show me\" before a list keeps the list's media type")
    func showVerbBeforeList() {
        #expect(planner.confidentPlan(for: "show me popular movies")?.mediaType == .movie)
        #expect(planner.confidentPlan(for: "Show me the top rated movies")?.mediaType == .movie)
        #expect(planner.confidentPlan(for: "show me trending shows")?.mediaType == .tv)
    }

    @Test("one lead straight after another is all lead", arguments: [
        ("who is in the cast of Friends", "Friends"),
        ("who's in the cast of The Bear", "The Bear"),
        ("who is in the main cast of Heat", "Heat")
    ])
    func chainedLeads(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .castOf)
        #expect(plan?.title == title)
    }

    @Test("extra spaces inside a lead do not hide it", arguments: [
        ("who  directed Jaws", "Jaws"), ("director  of   Jaws", "Jaws"), ("cast  of The  Matrix", "The Matrix")
    ])
    func extraSpaces(_ prompt: String, title: String) {
        #expect(planner.confidentPlan(for: prompt)?.title == title)
    }

    @Test("more ways to ask for the cast", arguments: [
        ("who was in Jaws", "Jaws"),
        ("who's starring in Dune", "Dune"),
        ("who is starring in Dune", "Dune"),
        ("who acts in Heat", "Heat"),
        ("who appeared in Seinfeld", "Seinfeld"),
        ("who was cast in Barbie", "Barbie"),
        ("which actors are in Alien", "Alien"),
        ("actresses in Little Women", "Little Women")
    ])
    func castLeads(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .castOf)
        #expect(plan?.title == title)
    }

    @Test("a role phrase longer than another lead is read whole", arguments: [
        ("who is the director of photography of The Revenant", "The Revenant", "Director of Photography"),
        ("director of photography for Dune", "Dune", "Director of Photography"),
        ("who wrote the screenplay for Chinatown", "Chinatown", "Screenwriter"),
        ("who wrote the script for Alien", "Alien", "Screenwriter"),
        ("who wrote the music for Star Wars", "Star Wars", "Original Music Composer"),
        ("who wrote the score for Jaws", "Jaws", "Original Music Composer"),
        ("who composed the soundtrack for Interstellar", "Interstellar", "Original Music Composer"),
        ("who composed the score of Jaws", "Jaws", "Original Music Composer"),
        ("who did the music for Dune", "Dune", "Original Music Composer"),
        ("executive producer of The Dark Knight", "The Dark Knight", "Executive Producer"),
        ("who wrote and directed Pulp Fiction", "Pulp Fiction", "Director"),
        ("who directed and wrote Get Out", "Get Out", "Director"),
        ("screenwriter of Fight Club", "Fight Club", "Screenwriter")
    ])
    func longRolePhrases(_ prompt: String, title: String, role: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .crewRole)
        #expect(plan?.title == title)
        #expect(plan?.crewRole == role)
    }

    @Test("more ways to ask who made a title", arguments: [
        ("who made Jaws", "Jaws", "Director"),
        ("who edited Whiplash", "Whiplash", "Editor"),
        ("who scored Psycho", "Psycho", "Original Music Composer"),
        ("who executive produced Chernobyl", "Chernobyl", "Executive Producer"),
        ("directors of The Matrix", "The Matrix", "Director"),
        ("writers of Seinfeld", "Seinfeld", "Writer"),
        ("producers of The Sopranos", "The Sopranos", "Producer")
    ])
    func crewLeads(_ prompt: String, title: String, role: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .crewRole)
        #expect(plan?.title == title)
        #expect(plan?.crewRole == role)
    }

    @Test("the role asked for is the one named first, whatever the title contains")
    func roleNamedFirstWins() {
        let plan = planner.confidentPlan(for: "producer of Who Wrote That")

        #expect(plan?.title == "Who Wrote That")
        #expect(plan?.crewRole == "Producer")
    }

    @Test("\"music by\" is followed by a person, not a title", arguments: [
        "music by Hans Zimmer", "movies with music by Hans Zimmer", "films scored by Hans Zimmer"
    ])
    func musicByPerson(_ prompt: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == ["Hans Zimmer"])
        #expect(plan?.crewRole == "Original Music Composer")
    }

    @Test("more ways to ask who made a title", arguments: [
        ("which director made Vertigo", "Vertigo", "Director"),
        ("what director made Jaws", "Jaws", "Director"),
        ("who shot Blade Runner 2049", "Blade Runner 2049", "Director of Photography"),
        ("tell me who shot The Revenant", "The Revenant", "Director of Photography"),
        ("who created Breaking Bad", "Breaking Bad", "Creator"),
        ("who created The Truman Show", "The Truman Show", "Creator"),
        ("creator of Fleabag", "Fleabag", "Creator"),
        ("creators of Stranger Things", "Stranger Things", "Creator")
    ])
    func crewLeads(_ prompt: String, title: String, job: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .crewRole)
        #expect(plan?.title == title)
        #expect(plan?.crewRole == job)
    }

    @Test("\"who shot\" and \"who created\" inside a title are not questions", arguments: [
        "The Man Who Shot Liberty Valance", "the man who shot liberty valance", "The Man Who Created Heroes"
    ])
    func whoInsideTitle(_ title: String) {
        #expect(planner.confidentPlan(for: title) == SearchPlan(intent: .find, title: title))

        let castPlan = planner.confidentPlan(for: "cast of \(title)")
        #expect(castPlan?.intent == .castOf)
        #expect(castPlan?.title == title)

        #expect(planner.confidentPlan(for: "movies like \(title)")?.title == title)
    }

    @Test("a question that is also the start of a title keeps the whole prompt", arguments: [
        "Who Shot Pat?", "who shot jaws", "More Like Paul"
    ])
    func questionThatMayBeTitle(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.promptAsTitle == prompt)
    }

    @Test("\"more like\" asks for similar titles", arguments: [
        ("more like The Office", "The Office", nil),
        ("something more like Heat", "Heat", nil),
        ("shows more like Dark", "Dark", SearchPlan.MediaType.tv)
    ])
    func moreLike(_ prompt: String, title: String, mediaType: SearchPlan.MediaType?) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == title)
        #expect(plan?.mediaType == mediaType)
    }

    @Test("\"more like that\" names no title")
    func moreLikePronoun() {
        #expect(planner.confidentPlan(for: "more like that") == nil)
    }

    @Test("\"but more like\" is a remark about the title before it", arguments: [
        "Die Hard but more like a comedy", "movies like Die Hard but more like a comedy"
    ])
    func butMoreLike(_ prompt: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .similar)
        #expect(plan?.title == "Die Hard")
    }

    @Test("\"from the creator of X\" describes titles and does not ask who created X", arguments: [
        "sci-fi shows from the creator of Lost", "a drama by the creators of Friends"
    ])
    func fromTheCreator(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
    }

}
