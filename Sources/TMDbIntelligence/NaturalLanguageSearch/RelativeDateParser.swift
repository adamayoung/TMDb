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
        if let ending = recentYear(endingRangeFrom: terms, in: words) {
            // Nothing but "since" can have a year on one side and count from now on the other.
            return ending.offset == 0 ? .since(ending.start) : nil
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
        if let date = lastYear(words) ?? nextYear(words) ?? yearsAgo(words) {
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

    static let rangeJoins: Set = ["and", "to", "through", "thru", "until", "till"]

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

    /// The first year of a range that ends this year or last year, and which of them it
    /// is, counted from the current one: "from 2010 to this year".
    private static func recentYear(
        endingRangeFrom terms: [Term],
        in words: [String]
    ) -> (start: Int, offset: Int)? {
        guard let term = terms.first, words.count >= term.words.upperBound + 3,
              rangeJoins.contains(words[term.words.upperBound]),
              ["year", "year's"].contains(words[term.words.upperBound + 2])
        else {
            return nil
        }
        switch words[term.words.upperBound + 1] {
        case "this": return (term.years.lowerBound, 0)
        case "last", "past": return (term.years.lowerBound, -1)
        default: return nil
        }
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
