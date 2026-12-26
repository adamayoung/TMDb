//
//  RelativeDateParser.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Parses a symbolic ``SearchPlan/RelativeDate`` from a normalized prompt.
///
/// A date is built from the years and decades the prompt names and the words
/// around each one: two of them joined make a range ("2010 to 2015", "the 80s
/// and 90s"), and a word such as "after", "since", "before" or "until" leaves
/// one end open.
///
enum RelativeDateParser {

    static func parse(_ normalized: String) -> SearchPlan.RelativeDate? {
        let words = normalized.split { $0 == " " || $0 == "–" || $0 == "—" }.map(String.init)
        let terms = terms(in: words)

        if let range = range(terms, in: words) {
            return range
        }
        if let date = lastNYears(words, besideOtherDate: !terms.isEmpty) {
            return date
        }
        if let date = bounded(terms, in: words) {
            return date
        }
        if joinsLastYearToThis(words) {
            return .lastNYears(1)
        }
        if let date = thisYear(words) {
            return date
        }
        if let date = lastYear(words) {
            return date
        }
        if SearchPlanLexicon.contains(normalized, anyOf: ["recent", "recently"]) {
            return .recent
        }
        return nil
    }

}

// MARK: - Years and decades

extension RelativeDateParser {

    /// A year or decade the prompt names, with the words that belong to it.
    private struct Term {

        /// The first and last year it covers.
        let years: ClosedRange<Int>

        /// The decade's first year, when it is a whole decade.
        let decade: Int?

        /// Where it sits in the prompt's words. "the early 90s" is three words.
        let words: Range<Int>

    }

    private static let partsOfDecade = ["early": 0 ... 3, "mid": 4 ... 6, "late": 7 ... 9]

    /// Words a spelled-out decade follows when it is a date. The film "The
    /// Roaring Twenties" has none of them before "Twenties".
    private static let decadeLeads: Set = [
        "in", "from", "of", "since", "before", "after", "until", "till", "during", "to", "and", "through"
    ]

    private static func terms(in words: [String]) -> [Term] {
        var terms: [Term] = []
        var index = words.startIndex
        while index < words.endIndex {
            if let term = term(at: index, in: words) {
                terms.append(term)
                index = term.words.upperBound
            } else {
                index += 1
            }
        }
        return terms
    }

    private static func term(at start: Int, in words: [String]) -> Term? {
        var index = start
        let hasArticle = words[index] == "the"
        if hasArticle {
            index += 1
        }
        var part: ClosedRange<Int>?
        if index < words.endIndex, let offsets = partsOfDecade[words[index]] {
            part = offsets
            index += 1
        }
        guard index < words.endIndex else {
            return nil
        }

        let word = words[index]
        let span = start ..< index + 1
        if part == nil, SearchPlanLexicon.isYear(word), let year = Int(word) {
            return Term(years: year ... year, decade: nil, words: span)
        }

        let isIntroduced = hasArticle || part != nil || (start > 0 && decadeLeads.contains(words[start - 1]))
        let spelled = isIntroduced ? SearchPlanLexicon.spelledDecades[word] : nil
        guard let decade = SearchPlanLexicon.decadeStart(word) ?? spelled else {
            return nil
        }
        guard let part else {
            return Term(years: decade ... decade + 9, decade: decade, words: span)
        }
        return Term(years: decade + part.lowerBound ... decade + part.upperBound, decade: nil, words: span)
    }

}

// MARK: - Ranges

extension RelativeDateParser {

    private static let rangeJoins: Set = ["and", "to", "through", "thru", "until", "till"]

    /// Two dates with a joining word, or nothing, between them. A hyphen is
    /// already a space by now, so "2010-2015" is two years side by side.
    private static func range(_ terms: [Term], in words: [String]) -> SearchPlan.RelativeDate? {
        for (first, second) in zip(terms, terms.dropFirst()) {
            let joins = words[first.words.upperBound ..< second.words.lowerBound]
            guard joins.isEmpty || (joins.count == 1 && joins.allSatisfy(rangeJoins.contains)) else {
                continue
            }
            return .between(
                start: min(first.years.lowerBound, second.years.lowerBound),
                end: max(first.years.upperBound, second.years.upperBound)
            )
        }
        return nil
    }

}

// MARK: - This year and the ones before it

extension RelativeDateParser {

    private static let lastWords: Set = ["last", "past"]
    private static let yearWords: Set = ["year", "year's"]
    private static let vagueCounts = ["couple": 2, "few": 3]

    /// Words after which "last year" at the start of a prompt is a title:
    /// "Last Year at Marienbad", "The Last Year of Darkness".
    private static let titleJoins: Set = ["at", "in", "of"]

    /// Whether a normalized prompt names this year, and not as the opening of a title.
    static func hasThisYear(_ normalized: String) -> Bool {
        thisYearIndex(in: normalized.split(separator: " ").map(String.init)) != nil
    }

    /// Whether a normalized prompt names last year or the last few years, and not as
    /// the opening of a title.
    static func hasLastYears(_ normalized: String) -> Bool {
        let words = normalized.split(separator: " ").map(String.init)
        if lastYearIndex(in: words) != nil {
            return true
        }
        guard let index = yearCount(in: words)?.index else {
            return false
        }
        return !isOpening(index, in: words)
    }

    /// Whether a normalized prompt has a number of years in it: "the last 5 years".
    static func hasYearCount(_ normalized: String) -> Bool {
        yearCount(in: normalized.split(separator: " ").map(String.init)) != nil
    }

    private static func thisYear(_ words: [String]) -> SearchPlan.RelativeDate? {
        thisYearIndex(in: words).map { openEnded(0 ... 0, at: $0, in: words) ?? .thisYear }
    }

    private static func lastYear(_ words: [String]) -> SearchPlan.RelativeDate? {
        guard let index = lastYearIndex(in: words) else {
            return nil
        }
        return openEnded(-1 ... -1, at: index, in: words)
            ?? (DateComparison(before: index, in: words) == .since ? .lastNYears(1) : .lastYear)
    }

    /// An open end gives way to another date, which it would hide: "after 2010 but
    /// before the last 5 years".
    private static func lastNYears(_ words: [String], besideOtherDate: Bool) -> SearchPlan.RelativeDate? {
        guard let count = yearCount(in: words) else {
            return nil
        }
        guard let date = openEnded(-count.years ... 0, at: count.index, in: words) else {
            return .lastNYears(count.years)
        }
        return besideOtherDate ? nil : date
    }

    /// The date for the years around the phrase at `index` ("before last year"), or
    /// `nil` when the prompt asks for the phrase itself.
    ///
    /// `years` is what the phrase covers, counted from the current year.
    private static func openEnded(
        _ years: ClosedRange<Int>,
        at index: Int,
        in words: [String]
    ) -> SearchPlan.RelativeDate? {
        switch DateComparison(before: index, in: words) {
        case .after:
            let start = years.upperBound + 1
            return start == 0 ? .thisYear : .yearsFromNow(start: start, end: nil)

        // "Until last year" has that year in it. "Until the last few years" stops short of them.
        case .until where years.count == 1:
            return .yearsFromNow(start: nil, end: years.upperBound)

        case .before, .until:
            return .yearsFromNow(start: nil, end: years.lowerBound - 1)

        case .since, nil:
            return nil
        }
    }

    /// Whether a prompt joins last year to this one: "from last year until this year".
    private static func joinsLastYearToThis(_ words: [String]) -> Bool {
        guard let last = lastYearIndex(in: words), let this = thisYearIndex(in: words), this == last + 3 else {
            return false
        }
        return rangeJoins.contains(words[last + 2])
    }

    private static func isOpening(_ index: Int, in words: [String]) -> Bool {
        words[..<index].allSatisfy(SearchPlanLexicon.articles.contains)
    }

    private static func thisYearIndex(in words: [String]) -> Int? {
        words.indices.dropLast().first { index in
            words[index] == "this" && yearWords.contains(words[index + 1])
                && !(index == 0 && isTitleAfterThisYears(words))
        }
    }

    /// Whether a prompt is "this year's" and one word that asks for nothing, as in
    /// the film "This Year's Love".
    private static func isTitleAfterThisYears(_ words: [String]) -> Bool {
        guard words.count == 3, words[1] == "year's" else {
            return false
        }
        return SearchPlanLexicon.mediaType(in: words[2]) == nil && !SearchPlanLexicon.hasGenre(words[2])
            && SearchPlanLexicon.listKind(in: words[2]) == nil
    }

    private static func lastYearIndex(in words: [String]) -> Int? {
        words.indices.dropLast().first { index in
            lastWords.contains(words[index]) && yearWords.contains(words[index + 1])
                && !(isOpening(index, in: words) && isTitle(followedBy: words.dropFirst(index + 2)))
        }
    }

    /// Whether "last year" is the start of a title, given the words after it. "The
    /// last year of Tom Hanks movies" is not one.
    private static func isTitle(followedBy words: ArraySlice<String>) -> Bool {
        let rest = words.joined(separator: " ")
        return words.first.map(titleJoins.contains) == true
            && SearchPlanLexicon.mediaType(in: rest) == nil && !SearchPlanLexicon.hasGenre(rest)
    }

    /// The number of years in "the last five years", and where "last" stands.
    private static func yearCount(in words: [String]) -> (index: Int, years: Int)? {
        for index in words.indices where lastWords.contains(words[index]) {
            let rest = words[(index + 1)...]
            guard let next = rest.first else {
                continue
            }
            if next == "decade" {
                return (index, 10)
            }
            let unit = rest.dropFirst().first { next != "couple" || $0 != "of" }
            guard let count = vagueCounts[next] ?? RuntimeRatingParser.number(next), let unit else {
                continue
            }
            if unit.hasPrefix("year") {
                return (index, count)
            }
            if unit.hasPrefix("decade") {
                return (index, count * 10)
            }
        }
        return nil
    }

}

// MARK: - Open-ended dates

extension RelativeDateParser {

    private enum Bound {
        case lower(Int)
        case upper(Int)
    }

    private static let orLater: Set = [
        "onwards", "onward", "or later", "or newer", "or after", "and later", "and newer", "and after",
        "to now", "to present", "to today", "until now", "till now"
    ]
    private static let orEarlier: Set = [
        "or earlier", "or older", "or before", "and earlier", "and older", "and before"
    ]

    /// One date, or a date with an open end, or two open ends that close each
    /// other ("after 2010 and before 2015").
    private static func bounded(_ terms: [Term], in words: [String]) -> SearchPlan.RelativeDate? {
        var lower: Int?
        var upper: Int?
        for term in terms {
            switch bound(of: term, in: words) {
            case .lower(let year): lower = lower ?? year
            case .upper(let year): upper = upper ?? year
            case nil: break
            }
        }

        if let lower, let upper, lower <= upper {
            return .between(start: lower, end: upper)
        }
        if let lower {
            return .since(lower)
        }
        if let upper {
            return .upTo(upper)
        }

        guard let term = terms.first else {
            return nil
        }
        if let decade = term.decade {
            return .decade(decade)
        }
        if term.years.count == 1 {
            return .exactYear(term.years.lowerBound)
        }
        return .between(start: term.years.lowerBound, end: term.years.upperBound)
    }

    private static func bound(of term: Term, in words: [String]) -> Bound? {
        let trailing = words[term.words.upperBound...].prefix(2)
        let phrases = [trailing.prefix(1), trailing].map { $0.joined(separator: " ") }

        switch DateComparison(before: term.words.lowerBound, in: words) {
        case .after: return .lower(term.years.upperBound + 1)
        case .since: return .lower(term.years.lowerBound)
        case .before: return .upper(term.years.lowerBound - 1)
        case .until: return .upper(term.years.upperBound)
        case nil where !orLater.isDisjoint(with: phrases): return .lower(term.years.lowerBound)
        case nil where !orEarlier.isDisjoint(with: phrases): return .upper(term.years.upperBound)
        case nil: return nil
        }
    }

}
