//
//  SearchPlanSlotExtraction.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Extracts a title from a prompt by stripping the leading intent phrase and any
/// trailing slot clause (date / runtime / rating). The residual is the title, in
/// its original casing (for searching).
///
enum TitleExtractor {

    ///
    /// A title and the words around it.
    ///
    struct Extraction: Equatable {

        /// The title, in its original casing.
        let title: String

        /// Everything in the prompt that is not the title. Dates and media types
        /// are read from here, so "2049" in "movies like Blade Runner 2049" or
        /// "Show" in "cast of The Truman Show" is not mistaken for a filter.
        let context: String

        /// Whether "the movie" or "the film" came right before the title, which
        /// says what kind of title it is. "movies like" does not.
        let isMarkedAsMovie: Bool

    }

    /// Media-type filler a user adds to disambiguate ("cast of the show The Crown"),
    /// stripped from the front of the residual so it doesn't pollute the title.
    /// Only multi-word forms: bare "show "/"series " are too close to real titles
    /// (e.g. "Show Me a Hero"). Longer phrases first.
    private static let leadingFiller = [
        "the tv show ", "the tv series ", "the show ", "the series ",
        "tv show ", "tv series "
    ]

    /// Matched as written, unlike ``leadingFiller``: the capital tells "the movie
    /// Jaws" from the title "The Movie Emperor".
    private static let leadingMovieFiller = ["the movie ", "The movie ", "the film ", "The film "]

    /// Characters removed from both ends of a title. "!" is not among them: a
    /// question ends in "?", but "!" is usually the title's own ("Mamma Mia!").
    private static let titleEdges = CharacterSet(charactersIn: " \t\n\"'“”‘’.,?")

    static func title(from prompt: String, strippingLeads leads: [String]) -> String {
        extract(from: prompt, strippingLeads: leads).title
    }

    static func extract(from prompt: String, strippingLeads leads: [String]) -> Extraction {
        // Leads are written with single spaces, so "who  directed Jaws" would
        // otherwise hide its lead.
        let prompt = prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ")

        // 1. The title is what follows the earliest matching lead phrase.
        let (lead, afterLead) = splitting(prompt, afterLeads: leads)

        // 2. Set aside leading media-type filler ("the show", "the series", …).
        let (filler, unfilled) = splittingLeadingFiller(afterLead)

        // 3. Set aside a trailing slot clause.
        let (title, clause) = splittingTrailingClause(unfilled)

        return Extraction(
            title: title.trimmingCharacters(in: titleEdges),
            context: [lead, filler, clause].joined(separator: " "),
            isMarkedAsMovie: leadingMovieFiller.contains(filler)
        )
    }

    /// Extracts a person's name. Names do not contain words such as "in" or
    /// "from", so the name ends at the first of them whatever comes next.
    static func personName(from prompt: String, strippingLeads leads: [String]) -> String {
        let words = splitting(prompt, afterLeads: leads).rest.split(whereSeparator: \.isWhitespace).map(String.init)
        let name = words
            .prefix { !SearchPlanLexicon.isSlotStart(SearchPlanLexicon.normalize($0)) }
            .joined(separator: " ")
        return name.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation.union(.whitespaces))
    }

    private static func splitting(_ prompt: String, afterLeads leads: [String]) -> (lead: String, rest: String) {
        // Leads are written with a straight apostrophe; iOS types a curly one. The
        // match is made on a folded copy and mapped back by character offset, so
        // apostrophes in the rest of the prompt are left as typed.
        let folded = prompt.replacingOccurrences(of: "’", with: "'")
        // The earliest lead, and the longest of those that start there ("movies
        // with music by" over "movies with").
        let earliest = leads
            .compactMap { folded.range(of: $0, options: [.caseInsensitive]) }
            .min { ($0.lowerBound, $1.upperBound) < ($1.lowerBound, $0.upperBound) }
        guard var end = earliest?.upperBound else {
            return ("", prompt)
        }
        // A lead straight after a lead is still lead: "who is in the cast of Friends".
        while let next = endOfLead(startingAt: end, in: folded, leads: leads) {
            end = next
        }
        let length = folded.distance(from: folded.startIndex, to: end)
        return (String(prompt.prefix(length)), String(prompt.dropFirst(length)))
    }

    /// Where a lead that begins at `start` ends, allowing for a "the" before it.
    private static func endOfLead(startingAt start: String.Index, in text: String, leads: [String]) -> String.Index? {
        var rest = text[start...].drop { $0 == " " }
        if rest.lowercased().hasPrefix("the ") {
            rest = rest.dropFirst(4)
        }
        return leads
            .compactMap {
                rest.range(of: $0.trimmingCharacters(in: .whitespaces), options: [.caseInsensitive, .anchored])
            }
            .filter { $0.upperBound == rest.endIndex || rest[$0.upperBound] == " " }
            .map(\.upperBound)
            .max()
    }

    private static func splittingLeadingFiller(_ text: String) -> (filler: String, rest: String) {
        let leading = text.drop { $0 == " " }
        for filler in leadingFiller where leading.lowercased().hasPrefix(filler) {
            return (filler, String(leading.dropFirst(filler.count)))
        }
        for filler in leadingMovieFiller where leading.hasPrefix(filler) {
            let rest = String(leading.dropFirst(filler.count))
            // "the movie from 2010" has no title after the filler, only a filter.
            if !TrailingSlotClause.begins(SearchPlanLexicon.normalize(rest)) {
                return (filler, rest)
            }
        }
        return ("", text)
    }

    /// Splits at the first word that begins a slot clause, but never where that
    /// would leave no title (the film "1917") or only an article ("The 80s").
    private static func splittingTrailingClause(_ text: String) -> (title: String, clause: String) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        for index in words.indices.dropFirst() {
            let clause = words[index...].joined(separator: " ")
            guard TrailingSlotClause.begins(SearchPlanLexicon.normalize(clause)) else {
                continue
            }
            let title = words[..<index].joined(separator: " ")
            if !SearchPlanLexicon.articles.contains(title.lowercased()) {
                return (title, clause)
            }
        }
        return (text, "")
    }

}

///
/// Parses a symbolic ``SearchPlan/RelativeDate`` from a normalized prompt.
///
enum RelativeDateParser {

    static func parse(_ normalized: String) -> SearchPlan.RelativeDate? {
        if let range = between(normalized) {
            return range
        }
        if let years = lastNYears(normalized) {
            return .lastNYears(years)
        }
        if let decade = decade(normalized) {
            return .decade(decade)
        }
        if let year = exactYear(normalized) {
            return .exactYear(year)
        }
        if SearchPlanLexicon.contains(normalized, "this year") {
            return .thisYear
        }
        if SearchPlanLexicon.contains(normalized, anyOf: ["recent", "recently"]) {
            return .recent
        }
        return nil
    }

    private static func between(_ text: String) -> SearchPlan.RelativeDate? {
        let words = text.split(separator: " ").map(String.init)
        guard let andIndex = words.firstIndex(of: "and"), andIndex > 0, andIndex < words.count - 1 else {
            return nil
        }
        guard let start = year(words[andIndex - 1]), let end = year(words[andIndex + 1]) else {
            return nil
        }
        return .between(start: min(start, end), end: max(start, end))
    }

    private static func lastNYears(_ text: String) -> Int? {
        let words = text.split(separator: " ").map(String.init)
        // Need a 3-word window: "last" <count> "year(s)".
        guard let lastIndex = words.firstIndex(of: "last"), lastIndex + 2 < words.count else {
            return nil
        }
        guard let count = Int(words[lastIndex + 1]) else {
            return nil
        }
        guard words[lastIndex + 2].hasPrefix("year") else {
            return nil
        }
        return count
    }

    private static func decade(_ text: String) -> Int? {
        for word in text.split(separator: " ") {
            let lower = word.lowercased()
            guard lower.hasSuffix("s") else { continue }
            let digits = String(lower.dropLast())
            guard digits.allSatisfy(\.isNumber), !digits.isEmpty else { continue }
            if digits.count == 4, let value = Int(digits) {
                return value
            }
            if digits.count == 2, let two = Int(digits) {
                return two <= 20 ? 2000 + two : 1900 + two
            }
        }
        return nil
    }

    private static func exactYear(_ text: String) -> Int? {
        for word in text.split(separator: " ") {
            if let year = year(String(word)) {
                return year
            }
        }
        return nil
    }

    private static func year(_ word: String) -> Int? {
        SearchPlanLexicon.isYear(word) ? Int(word) : nil
    }

}

///
/// Parses runtime ceiling and minimum-rating slots from a normalized prompt.
///
enum RuntimeRatingParser {

    static let wordNumbers = ["one": 1, "two": 2, "three": 3, "an": 1, "a": 1]

    static func runtimeMaxMinutes(_ normalized: String) -> Int? {
        let words = normalized.split(separator: " ").map(String.init)
        for (index, word) in words.enumerated() where word == "under" || word == "less" {
            // value is the next number-ish token
            let valueIndex = (word == "less" && index + 1 < words.count && words[index + 1] == "than")
                ? index + 2 : index + 1
            guard valueIndex < words.count else { continue }
            let value = Int(words[valueIndex]) ?? wordNumbers[words[valueIndex]]
            guard let value, valueIndex + 1 < words.count else { continue }
            let unit = words[valueIndex + 1]
            if unit.hasPrefix("hour") {
                return value * 60
            }
            if unit.hasPrefix("min") {
                return value
            }
        }
        return nil
    }

    static func minRating(_ normalized: String) -> Double? {
        if SearchPlanLexicon.contains(normalized, anyOf: [
            "highly rated", "top rated", "best rated", "acclaimed", "critically acclaimed"
        ]) {
            return 7.0
        }
        if SearchPlanLexicon.hasRatingCue(normalized) {
            return 6.5
        }
        return nil
    }

}
