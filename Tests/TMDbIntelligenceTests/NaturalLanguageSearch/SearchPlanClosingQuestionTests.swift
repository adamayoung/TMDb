//
//  SearchPlanClosingQuestionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that put the title first and end in the question: "Jaws cast".
///
@Suite("Search plans for a title followed by a question")
struct SearchPlanClosingQuestionTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a title followed by \"cast\" asks for its cast", arguments: [
        ("Jaws cast", "Jaws"),
        ("breaking bad cast", "breaking bad"),
        ("Game of Thrones cast?", "Game of Thrones"),
        ("Succession cast list", "Succession"),
        ("Jaws full cast", "Jaws"),
        ("Shrek voice cast", "Shrek"),
        ("See cast", "See"),
        ("The Great cast", "The Great"),
        ("Inception's cast", "Inception"),
        ("Inception’s cast", "Inception"),
        ("The Simpsons' cast", "The Simpsons"),
        ("Ocean's Eleven cast", "Ocean's Eleven"),
        ("Cast Away cast", "Cast Away"),
        ("Peaky Blinders cast please", "Peaky Blinders")
    ])
    func cast(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .castOf)
        #expect(plan?.title == title)
        #expect(plan?.crewRole == nil)
    }

    @Test("a title followed by a role asks for the people in it", arguments: [
        ("Jaws director", "Jaws", "Director"),
        ("Schindler's List director", "Schindler's List", "Director"),
        ("Fight Club writer", "Fight Club", "Writer"),
        ("Chinatown screenwriter", "Chinatown", "Screenwriter"),
        ("Titanic composer", "Titanic", "Original Music Composer"),
        ("Whiplash editor", "Whiplash", "Editor"),
        ("Jaws producer", "Jaws", "Producer"),
        ("Jaws executive producer", "Jaws", "Executive Producer"),
        ("The Revenant cinematographer", "The Revenant", "Director of Photography"),
        ("Breaking Bad creator", "Breaking Bad", "Creator")
    ])
    func role(_ prompt: String, title: String, job: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .crewRole)
        #expect(plan?.title == title)
        #expect(plan?.crewRole == job)
    }

    @Test("a title that has a genre, mood or year in it is still a title", arguments: [
        ("Blade Runner 2049 cast", "Blade Runner 2049"),
        ("1917 cast", "1917"),
        ("Scary Movie cast", "Scary Movie"),
        ("Family Guy cast", "Family Guy"),
        ("War Horse cast", "War Horse"),
        ("The War with Grandpa cast", "The War with Grandpa"),
        ("American Horror Story cast", "American Horror Story")
    ])
    func cueInTitle(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .castOf)
        #expect(plan?.title == title)
        #expect(plan?.date == nil)
    }

    @Test("\"the show\" and \"the movie\" say what kind of title it is", arguments: [
        ("the show Fargo cast", SearchPlan.MediaType.tv), ("the movie Fargo cast", .movie)
    ])
    func mediaType(_ prompt: String, mediaType: SearchPlan.MediaType) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == "Fargo")
        #expect(plan?.mediaType == mediaType)
    }

    @Test("words that say which title is meant stay for the executor to read", arguments: [
        ("the Chernobyl series cast", "the Chernobyl series"), ("Fargo tv series cast", "Fargo tv series"),
        ("the Netflix show Dark cast", "the Netflix show Dark"), ("the 1984 Dune director", "the 1984 Dune"),
        ("I Love the 80s cast", "I Love the 80s"), ("The American director", "The American")
    ])
    func describedTitle(_ prompt: String, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.title == title)
        #expect(plan?.promptAsTitle == prompt)
    }

    @Test("the whole prompt is kept, because it may be a title", arguments: [
        "Death Cast", "The Ghost Writer", "Jaws director"
    ])
    func promptAsTitle(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt)?.promptAsTitle == prompt)
    }

    @Test("a prompt with no title before the last word stays a title search", arguments: [
        "The Director", "The Cast", "Cast", "Director", "The Creator", "best director", "film director",
        "famous director", "great director", "music director", "The Best Cast", "voice cast", "female director",
        "quién es el director", "películas del mismo director", "wie zit er in de cast", "chi è nel cast",
        "who's the director?", "what is the cast", "full cast", "Cast Away", "French directors",
        "which movies have the best cast", "French director", "British cast", "south korean writer",
        "Korean tv series cast",
        "a famous French director", "the best Italian cast"
    ])
    func noTitle(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .find, title: prompt))
    }

    @Test("a description is not taken for a title", arguments: [
        "horror director", "horror movie director", "horror tv show cast", "90s cast", "superhero movie cast",
        "a gripping crime movie with a great cast", "a feel-good comedy with a great cast",
        "a tense 90s drama with a strong ensemble cast", "sci-fi by a female director", "a thriller with great cast"
    ])
    func description(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == nil)
    }

    @Test("a phrase in front of the title decides, whatever the last word is", arguments: [
        ("cast of The Director", SearchPlan.Intent.castOf, "The Director"),
        ("who directed The Ghost Writer", .crewRole, "The Ghost Writer"),
        ("movies like The Ghost Writer", .similar, "The Ghost Writer")
    ])
    func leadingPhrase(_ prompt: String, intent: SearchPlan.Intent, title: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == intent)
        #expect(plan?.title == title)
        #expect(plan?.promptAsTitle == nil)
    }

}
