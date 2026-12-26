//
//  SearchPlanUncertainReadingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that have the shape of a request the rules read, but that the on-device
/// model may understand better or that say more than a plan can hold.
///
@Suite("Prompts the rules are not sure of")
struct SearchPlanUncertainReadingTests {

    private let extractor = MockPersonNameExtractor()

    private func planner(isNonEnglish: Bool = false) -> NaturalLanguageSearchPlanGenerator {
        let detector = MockPromptLanguageDetector()
        detector.isNonEnglish = isNonEnglish
        return NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(), personExtractor: extractor, languageDetector: detector
        )
    }

    @Test("a name in a prompt in another language is not certain", arguments: [
        "Beste Nederlandse films", "Die besten Disney Movies"
    ])
    func foreignPrompt(_ prompt: String) {
        #expect(planner(isNonEnglish: true).confidentPlan(for: prompt) == nil)
    }

    @Test("a kind of film with a capital is not certainly a name", arguments: [
        "Classic movies", "Superhero movies", "Comic Book movies", "Underrated films", "Hidden Gems movies"
    ])
    func description(_ prompt: String) {
        #expect(planner().confidentPlan(for: prompt) == nil)
    }

    @Test("a plan has one nationality and one mood, so a prompt with two is not half read", arguments: [
        "french and italian movies", "French and Italian movies", "funny scary movies"
    ])
    func twoOfAKind(_ prompt: String) {
        #expect(planner().confidentPlan(for: prompt) == nil)
        #expect(planner().tentativePlan(for: prompt) == nil)
    }

    @Test("a date after \"like X\" is read whole", arguments: [
        ("movies like Heat from 2000 to 2010", SearchPlan.RelativeDate.between(start: 2000, end: 2010)),
        ("movies similar to Heat from 2000 to 2010", .between(start: 2000, end: 2010)),
        ("movies like Heat up to 2010", .upTo(2010))
    ])
    func dateAfterTitle(_ prompt: String, date: SearchPlan.RelativeDate) {
        let plan = planner().confidentPlan(for: prompt)

        #expect(plan?.title == "Heat")
        #expect(plan?.date == date)
    }

    @Test("a second name that only recognition finds is kept")
    func recognisedSecondName() {
        extractor.result = ["Tom Hanks", "Meg Ryan"]

        let plan = planner().confidentPlan(for: "movies starring Tom Hanks with Meg Ryan set in New York")

        #expect(plan?.people == ["Tom Hanks", "Meg Ryan"])
    }

    @Test("\"on the air\" asks for series", arguments: ["what's on the air", "On the Air"])
    func onTheAir(_ prompt: String) {
        #expect(planner().confidentPlan(for: prompt)?.mediaType == .tv)
    }

}
