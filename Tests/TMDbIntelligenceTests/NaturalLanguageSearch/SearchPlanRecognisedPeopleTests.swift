//
//  SearchPlanRecognisedPeopleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that name people with different jobs, when name recognition has found the
/// names too. On a Mac it finds both (issue #634).
///
@Suite("By-person plans with a job for each recognised person")
struct SearchPlanRecognisedPeopleTests {

    private let extractor = MockPersonNameExtractor()

    private var planner: NaturalLanguageSearchPlanGenerator {
        NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: extractor,
            languageDetector: MockPromptLanguageDetector()
        )
    }

    @Test("a name only recognition finds is told apart from the one with the job")
    func recognisedNames() {
        extractor.result = ["Tom Hanks", "Steven Spielberg"]

        let plan = planner.confidentPlan(for: "what has Tom Hanks been in that was directed by Steven Spielberg")

        #expect(plan?.people == ["Tom Hanks"])
        #expect(plan?.crewRole == nil)
        #expect(plan?.crew == [.init(name: "Steven Spielberg", role: "Director")])
    }

    /// `NLTagger` gives both names, and also cuts, pads and splits them on some prompts.
    @Test("what recognition finds does not change a name the prompt's shape gives", arguments: [
        "movies with Tom Hanks directed by Steven Spielberg", "movies directed by Steven Spielberg with Tom Hanks",
        "Tom Hanks movies directed by Steven Spielberg"
    ], [
        ["Tom Hanks", "Steven Spielberg"], ["Steven Spielberg", "Tom Hanks"], ["Steven Spielberg"],
        ["Tom", "Hanks", "Steven", "Spielberg"], ["Tom Hanks", "directed by Steven Spielberg"], []
    ])
    func recognisedNamesInShape(_ prompt: String, recognised: [String]) {
        extractor.result = recognised

        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["Tom Hanks"],
            crew: [.init(name: "Steven Spielberg", role: "Director")]
        ))
    }

    @Test("a recognised name that is cut, padded or split is the one after the job", arguments: [
        ("Steven Spielberg", ["Steven"]),
        ("J.J. Abrams", ["J.J", "Abrams"]),
        ("Guillermo del Toro", ["Guillermo"]),
        ("Steven Spielberg", ["directed by Steven Spielberg"]),
        ("Steven Spielberg", ["by Steven Spielberg"])
    ])
    func recognisedPartOfName(_ director: String, recognised: [String]) {
        extractor.result = ["Tom Hanks"] + recognised

        let plan = planner.confidentPlan(for: "what has Tom Hanks been in that was directed by \(director)")

        #expect(plan?.people == ["Tom Hanks"])
        #expect(plan?.crewRole == nil)
        #expect(plan?.crew == [.init(name: director, role: "Director")])
    }

    @Test("recognised names that share a job stay together")
    func recognisedNamesInOneJob() {
        extractor.result = ["Joel Coen", "Ethan Coen"]

        let plan = planner.confidentPlan(for: "what has been in cinemas directed by Joel Coen and Ethan Coen")

        #expect(plan?.crew.isEmpty ?? true)
    }

}

#if canImport(NaturalLanguage)
    ///
    /// The planner that apps get. A Mac recognises both names, and a Simulator none.
    ///
    @Suite("By-person plans with a job for each person NLTagger finds")
    struct SearchPlanNLTaggerPeopleTests {

        private let planner = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: NLTaggerPersonNameExtractor(),
            languageDetector: NLLanguageRecognizerPromptDetector()
        )

        @Test("each person gets the job the prompt gives them", arguments: [
            "movies with Tom Hanks directed by Steven Spielberg",
            "movies directed by Steven Spielberg with Tom Hanks",
            "Tom Hanks movies directed by Steven Spielberg"
        ])
        func jobs(_ prompt: String) {
            #expect(planner.confidentPlan(for: prompt) == SearchPlan(
                intent: .byPerson,
                people: ["Tom Hanks"],
                crew: [.init(name: "Steven Spielberg", role: "Director")]
            ))
        }

    }
#endif
