//
//  GenreRequest+Filters.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

// MARK: - Reading the filters

extension GenreRequest {

    /// Where the words end that ask for and filter the titles, and a name or title
    /// follows. "with a rating above 8" has no name in it.
    static func endOfRequest(in words: [String]) -> Int {
        let normalized = words.map(SearchPlanLexicon.normalize)
        return words.indices.first {
            leads.contains(normalized[$0]) && !beginsWithRating(normalized[$0...])
        } ?? words.endIndex
    }

    /// The text the filters are read from. "At the cinema" is no list word, so the
    /// one it means is added.
    static func filterText(_ words: [String], _ modifiers: String) -> String {
        let isInCinemas = SearchPlanLexicon.contains(modifiers, anyOf: cinemaPhrases)
        return SearchPlanLexicon.normalize((words + (isInCinemas ? ["in cinemas"] : [])).joined(separator: " "))
    }

    private static let cinemaPhrases = ["the", "at", "at the"].flatMap { lead in
        ["cinema", "cinemas", "theater", "theaters", "theatre", "theatres"].map { "\(lead) \($0)" }
    }

    /// Whether some words begin with one such as "with a rating over 8/10", which has
    /// two numbers in one word.
    private static func beginsWithRating(_ words: ArraySlice<String>) -> Bool {
        let words = words.flatMap { $0.split(separator: " ").map(String.init) }
        return RuntimeRatingParser.beginsWithRating(words[...])
    }

    /// The date, runtime or rating after a person's name, normalized. A title can
    /// have such words in it.
    static func closingFilter(in words: ArraySlice<String>) -> String {
        guard let lead = words.first.map(SearchPlanLexicon.normalize), !similarLeads.contains(lead) else {
            return ""
        }
        let normalized = SearchPlanLexicon.normalize(words.joined(separator: " ")).split(separator: " ")
            .map(String.init)
        return normalized.dropFirst(SearchPlanLexicon.wordsBeforeSlots(normalized)).joined(separator: " ")
    }

}

// MARK: - Whether a plan has everything asked for

extension GenreRequest {

    /// Whether a plan has a filter for each word that asks for one. A date the
    /// parsers cannot read, as in "last month", must not be left out quietly.
    func isMet(by plan: SearchPlan) -> Bool {
        // "Rated" is a number's in "rated 8" and nobody's in "highly rated".
        let words = SearchPlanLexicon.droppingRatingPhrases(modifiers).split(separator: " ").map(String.init)
        if words.contains(where: SearchPlanLexicon.isDateWord), plan.date == nil {
            return false
        }
        if words.contains(where: { ["week", "month", "day"].contains($0) }), plan.list == nil {
            return false
        }
        let hasNumber = words.indices.contains { index in
            SearchPlanLexicon.isAmountWord(words[index])
                && ![index - 1, index + 1]
                .contains { words.indices.contains($0) && Self.countWords.contains(words[$0]) }
        }
        guard hasNumber else {
            return true
        }
        // The number in "the last 5 years".
        switch plan.date {
        case .lastNYears, .yearsFromNow: return true
        default: break
        }
        return plan.runtimeMinMinutes != nil || plan.runtimeMaxMinutes != nil
            || RuntimeRatingParser.numericRating(modifiers) != nil
    }

    /// "top 10 horror movies" and "10 best horror movies" ask for ten of them.
    private static let countWords: Set = ["top", "best"]

    /// The rating "best" stands for, which is that of "best rated".
    var minRating: Double? {
        SearchPlanLexicon.contains(modifiers, anyOf: ["best", "top", "greatest"]) ? 7 : nil
    }

    /// The date "new" stands for.
    var date: SearchPlan.RelativeDate? {
        SearchPlanLexicon.contains(modifiers, anyOf: ["new", "newest", "latest"]) ? .recent : nil
    }

}
