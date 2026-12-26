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

    /// Finds the title in a prompt.
    ///
    /// - Parameters:
    ///   - prompt: The prompt.
    ///   - leads: The phrases that a title follows.
    ///   - keepsClosingDecade: Whether a decade at the end with no word such as "from"
    ///     before it stays in the title, as in "I Love the 80s".
    static func extract(
        from prompt: String,
        strippingLeads leads: [String],
        keepingClosingDecade keepsClosingDecade: Bool = false
    ) -> Extraction {
        // Leads are written with single spaces, so "who  directed Jaws" would
        // otherwise hide its lead.
        let prompt = prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ")

        // 1. The title is what follows the earliest matching lead phrase.
        let (lead, afterLead) = splitting(prompt, afterLeads: leads)

        // 2. Set aside leading media-type filler ("the show", "the series", …).
        let (filler, unfilled) = splittingLeadingFiller(afterLead)

        // 3. Set aside a trailing slot clause.
        let (title, clause) = splittingTrailingClause(unfilled, keepingClosingDecade: keepsClosingDecade)

        return Extraction(
            title: title.trimmingCharacters(in: titleEdges),
            context: [lead, filler, clause].joined(separator: " "),
            isMarkedAsMovie: leadingMovieFiller.contains(filler)
        )
    }

    /// Words that begin a description of the films rather than continue a name:
    /// "movies with Tom Hanks that are critically acclaimed".
    private static let nameEnds: Set = ["that", "which", "who", "with"]

    /// Extracts a person's name. Names do not contain words such as "in" or
    /// "from", so the name ends at the first of them whatever comes next.
    static func personName(from prompt: String, strippingLeads leads: [String]) -> String {
        let words = splitting(prompt, afterLeads: leads).rest.split(whereSeparator: \.isWhitespace).map(String.init)
        // "2010-2015" normalizes to two words, and its first year starts the clause.
        // "In-sung" does too, and is still a name.
        let normalized = words.map { word in
            let parts = SearchPlanLexicon.normalize(word).split(separator: " ").map(String.init)
            return parts.first.flatMap { SearchPlanLexicon.isYear($0) ? $0 : nil } ?? parts.joined(separator: " ")
        }
        let end = min(
            SearchPlanLexicon.wordsBeforeSlots(normalized),
            normalized.firstIndex(where: nameEnds.contains) ?? normalized.count
        )
        return words.prefix(end).joined(separator: " ")
            .trimmingCharacters(in: SearchPlanLexicon.edgePunctuation.union(.whitespaces))
    }

    /// Words in front of "Tom Hanks movies" that may ask for the films or describe
    /// them rather than start the name: "Show me", "Best". They start titles too
    /// ("Top Gun", "Get Out"), so dropping them is the executor's decision.
    static let requestWords: Set = [
        "show", "me", "find", "get", "give", "list", "see", "watch", "search", "for", "recommend", "suggest",
        "any", "all", "some", "more", "most", "best", "top", "good", "great", "new", "newest", "latest", "watched"
    ]

    /// Removes the words that may ask for a person's films from in front of their
    /// name. Empty when nothing else is there, as in "Best movies".
    static func droppingRequestWords(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace)
            .drop { requestWords.contains(SearchPlanLexicon.normalize(String($0))) }
            .joined(separator: " ")
    }

    /// Removes "the" from "the best Tom Hanks", where it goes with "best". In "The
    /// Office" it is part of the title.
    static func droppingArticleBeforeRequest(_ name: String) -> String {
        let words = name.split(separator: " ").map { SearchPlanLexicon.normalize(String($0)) }
        guard words.count > 1, SearchPlanLexicon.articles.contains(words[0]), requestWords.contains(words[1]) else {
            return name
        }
        return name.split(separator: " ").dropFirst().joined(separator: " ")
    }

    /// Splits a prompt after the phrase that introduces the title. The first part
    /// keeps whatever came before that phrase.
    static func splitting(_ prompt: String, afterLeads leads: [String]) -> (lead: String, rest: String) {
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
    private static func splittingTrailingClause(
        _ text: String,
        keepingClosingDecade keepsClosingDecade: Bool
    ) -> (title: String, clause: String) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        for index in words.indices.dropFirst() {
            let clause = words[index...].joined(separator: " ")
            let normalized = SearchPlanLexicon.normalize(clause)
            guard TrailingSlotClause.begins(normalized) || isRelativeYear(clause),
                  !(keepsClosingDecade && SearchPlanLexicon.isDecade(normalized))
            else {
                continue
            }
            let title = words[..<index].joined(separator: " ")
            if !SearchPlanLexicon.articles.contains(title.lowercased()) {
                return (title, clause)
            }
        }
        return (text, "")
    }

    /// Whether a prompt closes with a phrase such as "this year" and no marker word
    /// before it. The small letters tell "movies like Heat last year" from the title
    /// "My Last Year".
    private static func isRelativeYear(_ clause: String) -> Bool {
        ["this year", "last year", "past year", "next year"]
            .contains(clause.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation))
    }

}
