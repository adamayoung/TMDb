//
//  SearchPlanLexicon+Slots.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The date, runtime and rating vocabulary: what counts as one, and where one
/// starts in a prompt.
///
extension SearchPlanLexicon {

    // MARK: - Years and decades

    static let spelledDecades = [
        "twenties": 1920, "thirties": 1930, "forties": 1940, "fifties": 1950, "sixties": 1960,
        "seventies": 1970, "eighties": 1980, "nineties": 1990, "noughties": 2000
    ]

    /// The first year of a decade written in digits: "90s", "1990s", "2000s",
    /// "80's". Two digits up to "20s" are this century.
    static func decadeStart(_ word: String) -> Int? {
        guard word.hasSuffix("s") else {
            return nil
        }
        var digits = word.dropLast()
        if digits.hasSuffix("'") {
            digits = digits.dropLast()
        }
        guard digits.allSatisfy(\.isNumber), let value = Int(digits), value.isMultiple(of: 10) else {
            return nil
        }
        switch digits.count {
        case 4: return (1800 ... 2090).contains(value) ? value : nil
        case 2: return value <= 20 ? 2000 + value : 1900 + value
        default: return nil
        }
    }

    /// A numeric decade: "90s", "1990s", "2000s".
    static func isDecade(_ word: String) -> Bool {
        decadeStart(word) != nil
    }

    /// A bare four-digit year from 1900 to 2099.
    static func isYear(_ word: String) -> Bool {
        word.count == 4 && word.allSatisfy(\.isNumber) && (word.hasPrefix("19") || word.hasPrefix("20"))
    }

    // MARK: - Cues

    static func hasDateCue(_ text: String) -> Bool {
        if contains(text, anyOf: ["decade", "recent", "this year", "last year", "classic"]) {
            return true
        }
        return text.split(separator: " ").map(String.init).contains { isDecade($0) || isYear($0) }
    }

    static func hasRuntimeCue(_ text: String) -> Bool {
        if contains(text, anyOf: ["minute", "minutes", "runtime", "feature length", "short film"]) {
            return true
        }
        if contains(text, "hour") || contains(text, "hours"), text.contains(where: \.isNumber) {
            return true
        }
        return contains(text, anyOf: ["under two hours", "over two hours", "less than"])
            || RuntimeRatingParser.runtimeMaxMinutes(text) != nil
    }

    static func hasRatingCue(_ text: String) -> Bool {
        contains(text, anyOf: [
            "highly rated", "top rated", "well rated", "acclaimed", "critically acclaimed",
            "best rated", "high rating", "good ratings", "well reviewed"
        ])
    }

    static func hasDiscoverCue(_ text: String) -> Bool {
        hasGenre(text) || hasMood(text) || hasDateCue(text) || hasRuntimeCue(text) || hasRatingCue(text)
    }

    // MARK: - Where a clause starts

    /// Removes a trailing date / runtime / rating clause (not genres) from a
    /// normalized string, used to recover the "X movies" shape for classification.
    ///
    /// This cuts at the first marker word whatever follows it, which suits text
    /// that names a person: names do not contain "in" or "from". Titles do, so
    /// ``TitleExtractor`` uses ``TrailingSlotClause`` instead.
    static func trimmingTrailingSlots(_ text: String) -> String {
        let words = text.split(separator: " ").map(String.init)
        return words.prefix(wordsBeforeSlots(words)).joined(separator: " ")
    }

    /// How many normalized words come before a date / runtime / rating clause.
    static func wordsBeforeSlots(_ words: [String]) -> Int {
        words.indices.first { isSlotStart(words, at: $0) } ?? words.count
    }

    /// Whether a normalized word can start a date / runtime / rating clause.
    static func isSlotStart(_ word: String) -> Bool {
        isDecade(word) || isYear(word) || slotStarts.contains(word)
    }

    private static let slotStarts: Set = [
        "under", "over", "rated", "from", "in", "released", "since", "before", "after", "during", "between",
        "until", "till"
    ]

    /// Markers that are two words, so that "Markie Post" and "Up" stay names.
    private static let pairedSlotStarts: Set = [
        "up to", "prior to", "newer than", "older than", "later than", "earlier than", "shorter than",
        "less than"
    ]

    private static func isSlotStart(_ words: [String], at index: Int) -> Bool {
        let word = words[index]
        if isSlotStart(word) {
            return true
        }
        guard index + 1 < words.count else {
            return false
        }
        let next = words[index + 1]
        if word == "pre" || word == "post" {
            return isYear(next) || isDecade(next)
        }
        return pairedSlotStarts.contains("\(word) \(next)")
    }

}
