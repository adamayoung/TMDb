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

    @Test("a phrase the planner knows is an English lead", arguments: [
        "cast of La vita è bella",
        "Who’s in La vita è bella?",
        "show me the cast of La vita è bella",
        "who directed Das Leben der Anderen",
        "movies like Cidade de Deus",
        "movies with Penélope Cruz",
        "what has Penélope Cruz been in"
    ])
    func englishLead(_ prompt: String) {
        #expect(SearchPlanLexicon.hasEnglishLead(prompt))
    }

    @Test("a foreign prompt or a bare title has no English lead", arguments: [
        "películas con Antonio Banderas",
        "films avec Marion Cotillard",
        "films de Jean-Luc Godard",
        "film horror italiani",
        "reparto de La casa de papel",
        "Das Leben der Anderen",
        "Meg Ryan films",
        ""
    ])
    func noEnglishLead(_ prompt: String) {
        #expect(!SearchPlanLexicon.hasEnglishLead(prompt))
    }

    @Test("movies or films after a name is found", arguments: [
        ("Meg Ryan films", "films"),
        ("Uma Thurman movies", "movies"),
        ("Uma Thurman Movies?", "movies"),
        ("Carice van Houten movies", "movies"),
        ("Meg Ryan films from the 90s", "films"),
        ("Uma Thurman movies 2003", "movies"),
        ("Beste Nederlandse films", "films")
    ])
    func pluralAfterName(_ prompt: String, plural: String) {
        #expect(SearchPlanLexicon.pluralAfterName(prompt) == plural)
    }

    @Test("movies or films anywhere else is not after a name", arguments: [
        "films de Jean-Luc Godard",
        "film horror italiani",
        "les meilleurs films",
        "reparto de Night at the Movies",
        "reparto de Scary Movie",
        "movies",
        "Films",
        ""
    ])
    func noPluralAfterName(_ prompt: String) {
        #expect(SearchPlanLexicon.pluralAfterName(prompt) == nil)
    }

}
