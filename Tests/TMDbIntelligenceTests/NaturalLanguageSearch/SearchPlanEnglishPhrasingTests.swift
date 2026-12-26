//
//  SearchPlanEnglishPhrasingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanLexicon English phrasing")
struct SearchPlanEnglishPhrasingTests {

    @Test("the question words leave out the title or name", arguments: [
        ("cast of La vita è bella", "cast of"),
        ("Who’s in La vita è bella?", "Who’s in"),
        ("show me the cast of La vita è bella", "show me the cast of"),
        ("movies like Cidade de Deus from the 90s", "movies like from the 90s"),
        ("movies with Penélope Cruz", "movies with"),
        ("penelope cruz movies directed by pedro almodovar", "movies directed by"),
        ("Penélope Cruz horror movies from the 90s", "horror movies from the 90s"),
        ("wie was de producer of regisseur van Titanic", "wie was de producer of")
    ])
    func questionWords(_ prompt: String, expected: String) throws {
        let words = try #require(SearchPlanLexicon.questionWords(in: prompt))

        #expect(words.split(separator: " ").joined(separator: " ") == expected)
    }

    @Test("a prompt without a phrase the planner knows has no question words", arguments: [
        "películas con Antonio Banderas",
        "films avec Marion Cotillard",
        "films de Jean-Luc Godard",
        "film horror italiani",
        "Das Leben der Anderen",
        "Meg Ryan films",
        "Beste Nederlandse films",
        ""
    ])
    func noQuestionWords(_ prompt: String) {
        #expect(SearchPlanLexicon.questionWords(in: prompt) == nil)
    }

    @Test("a name before movies or films is recognised", arguments: [
        "Meg Ryan films",
        "Uma Thurman Movies?",
        "Show me Uma Thurman movies",
        "Meg Ryan films from the 90s",
        "Uma Thurman movies 2003"
    ])
    func nameBeforePlural(_ prompt: String) {
        #expect(SearchPlanLexicon.isNameBeforePlural(prompt))
    }

    @Test("anything else before movies or films is not a name", arguments: [
        "films de Jean-Luc Godard",
        "film horror italiani",
        "les meilleurs films",
        "Die besten Disney Movies",
        "reparto de Night at the Movies",
        "reparto de Scary Movie",
        "Best movies",
        "movies",
        ""
    ])
    func noNameBeforePlural(_ prompt: String) {
        #expect(!SearchPlanLexicon.isNameBeforePlural(prompt))
    }

}
