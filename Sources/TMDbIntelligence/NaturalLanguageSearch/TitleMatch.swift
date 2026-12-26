//
//  TitleMatch.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

/// How closely a search result's title matches the title that was typed.
///
/// Case, accents, punctuation and spacing are ignored throughout, because people
/// type "Leon", "Wall-E" and "Alien 3" for "Léon", "WALL·E" and "Alien³". A number
/// matches in digits, words or Roman numerals, so "Rocky 2" is "Rocky II" and
/// "Ocean's 11" is "Ocean's Eleven".
enum TitleMatch: Equatable {

    /// The same title.
    case exact

    /// The same title apart from "the", "a" and "an": "Godfather" for "The
    /// Godfather", "Fast and Furious" for "The Fast and the Furious".
    case exactIgnoringArticles

    /// The title begins with the typed words: "E.T." for "E.T. the
    /// Extra-Terrestrial". "Alien" does not start "Aliens".
    case startsWith

    /// Any other result, which TMDb may have matched on a translated or
    /// alternative title that a search result does not carry.
    case other

    /// Whether it is the same title, give or take an article.
    var isExact: Bool {
        self == .exact || self == .exactIgnoringArticles
    }

    /// Compares the titles as written and again with their numbers written in digits,
    /// and keeps the closer match, so reading "I" or "X" as a number never loses a
    /// match the letters make. When either title is only a number they are compared
    /// just as written, so "7" does not begin "Seven Pounds".
    init(title: String, query: String) {
        let titleWords = Self.words(in: title)
        let typedWords = Self.words(in: query)
        let asWritten = Self.match(titleWords, typedWords)
        guard !TitleNumber.isOnlyNumber(titleWords), !TitleNumber.isOnlyNumber(typedWords) else {
            self = asWritten
            return
        }
        let withDigits = Self.match(
            TitleNumber.writingNumbersAsDigits(in: titleWords),
            TitleNumber.writingNumbersAsDigits(in: typedWords)
        )
        self = withDigits.weight > asWritten.weight ? withDigits : asWritten
    }

    private static func match(_ hyphenatedTitle: [String], _ hyphenatedTyped: [String]) -> TitleMatch {
        let titleWords = hyphenatedTitle.map { $0.filter { $0 != "-" } }
        let typedWords = hyphenatedTyped.map { $0.filter { $0 != "-" } }
        guard !titleWords.isEmpty, !typedWords.isEmpty else {
            return .other
        }
        guard titleWords.joined() != typedWords.joined() else {
            return .exact
        }

        let significantTitleWords = droppingArticles(from: titleWords)
        let typed = droppingArticles(from: typedWords).joined()
        guard significantTitleWords.joined() != typed else {
            return .exactIgnoringArticles
        }

        var leadingWords = ""
        for word in significantTitleWords.dropLast() {
            leadingWords += word
            guard typed.hasPrefix(leadingWords) else {
                break
            }
            if leadingWords == typed {
                return .startsWith
            }
        }
        return .other
    }

    /// Whether a phrase appears in a name as whole words: "Disney" in "Walt Disney
    /// Pictures", but not "Mar" in "Marvel Studios". A hyphen separates words, so
    /// "Hanna Barbera" is in "Hanna-Barbera Productions".
    static func isPhrase(_ phrase: String, in name: String) -> Bool {
        let phraseWords = unhyphenatedWords(in: phrase)
        let nameWords = unhyphenatedWords(in: name)
        guard !phraseWords.isEmpty, phraseWords.count <= nameWords.count else {
            return false
        }
        return (0 ... nameWords.count - phraseWords.count).contains {
            nameWords[$0 ..< $0 + phraseWords.count] == phraseWords[...]
        }
    }

    /// Whether a name ends with a phrase, as whole words: "Narnia" in "The Chronicles
    /// of Narnia". A hyphen separates words, as in ``isPhrase(_:in:)``.
    static func isPhrase(_ phrase: String, endingName name: String) -> Bool {
        let phraseWords = unhyphenatedWords(in: phrase)
        return !phraseWords.isEmpty && unhyphenatedWords(in: name).suffix(phraseWords.count) == phraseWords[...]
    }

    private static func unhyphenatedWords(in text: String) -> [Substring] {
        words(in: text).flatMap { $0.split(separator: "-") }
    }

    /// Each space-separated word reduced to its letters, digits and hyphens,
    /// lowercased and without accents. Punctuation inside a word does not split it,
    /// so "A.I." is "ai" and not the article "a" followed by "i". An ampersand on its
    /// own is the word "and" ("Law & Order"). The hyphens are for `TitleNumber`, and
    /// the comparison ignores them.
    static func words(in text: String) -> [String] {
        text.decomposedStringWithCompatibilityMapping
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace)
            .map { $0 == "&" ? "and" : $0.filter { $0.isLetter || $0.isNumber || $0 == "-" } }
            .filter { $0.contains { $0 != "-" } }
    }

    /// A title made only of articles ("The The") keeps them.
    static func droppingArticles(from words: [String]) -> [String] {
        let significantWords = words.filter { !SearchPlanLexicon.articles.contains($0) }
        return significantWords.isEmpty ? words : significantWords
    }

}

// MARK: - Ranking

extension TitleMatch {

    /// Ranks a search result by how well known it is, weighted by how closely its
    /// title matches. The result with the highest score is the one a typed title
    /// resolves to.
    ///
    /// TMDb has an obscure title named after almost every short one, so a match
    /// alone cannot decide: "E.T." (1 vote) must lose to "E.T. the
    /// Extra-Terrestrial" (12,557), while "Mad Max" (5,284) must still beat "Mad
    /// Max: Fury Road" (25,191). Votes measure how well known a title is.
    /// TMDb's `popularity` does not: it follows current trends, and runs far
    /// higher for TV series than for movies.
    func score(voteCount: Int?) -> Double {
        weight * (Double(voteCount ?? 0) + Self.baselineVotes)
    }

    /// How much one vote counts. A longer title needs 100 times the votes of an
    /// exact one to beat it, and a title that differs by an article needs a little
    /// over three times as many.
    private var weight: Double {
        switch self {
        case .exact: 10000
        case .exactIgnoringArticles: 3000
        case .startsWith: 100
        case .other: 1
        }
    }

    /// Votes credited to every title before its own, so that an exact title
    /// nobody has voted on yet still beats a longer one with a few hundred votes.
    /// It takes about 2,000 votes to overcome.
    private static let baselineVotes = 20.0

}
