//
//  RelativeDateParser+RecentYears.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Years counted from the current one: "this year", "the last five years", "two years
/// ago".
///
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

    /// Whether a normalized prompt has a number of years in it: "the last 5 years", "5
    /// years ago".
    static func hasYearCount(_ normalized: String) -> Bool {
        let words = normalized.split(separator: " ").map(String.init)
        return yearCount(in: words) != nil || yearsAgo(words) != nil
    }

    static func thisYear(_ words: [String]) -> SearchPlan.RelativeDate? {
        thisYearIndex(in: words).map { openEnded(0 ... 0, at: $0, in: words) ?? .thisYear }
    }

    static func lastYear(_ words: [String]) -> SearchPlan.RelativeDate? {
        guard let index = lastYearIndex(in: words) else {
            return nil
        }
        return openEnded(-1 ... -1, at: index, in: words)
            ?? (DateComparison(before: index, in: words) == .since ? .lastNYears(1) : .lastYear)
    }

    static func nextYear(_ words: [String]) -> SearchPlan.RelativeDate? {
        let index = words.indices.dropLast().first { index in
            words[index] == "next" && yearWords.contains(words[index + 1])
                && !(isOpening(index, in: words) && isTitle(followedBy: words.dropFirst(index + 2)))
        }
        guard let index else {
            return nil
        }
        return openEnded(1 ... 1, at: index, in: words)
            ?? .yearsFromNow(start: 1, end: DateComparison(before: index, in: words) == .since ? nil : 1)
    }

    /// Reads "two years ago". "A few years ago" names no year.
    static func yearsAgo(_ words: [String]) -> SearchPlan.RelativeDate? {
        guard let ago = words.firstIndex(of: "ago"), ago >= 2, words[ago - 1].hasPrefix("year"),
              let count = RuntimeRatingParser.number(words[ago - 2]), count > 0
        else {
            return nil
        }
        if let date = openEnded(-count ... -count, at: ago - 2, in: words) {
            return date
        }
        guard DateComparison(before: ago - 2, in: words) != .since else {
            return .lastNYears(count)
        }
        return count == 1 ? .lastYear : .yearsFromNow(start: -count, end: -count)
    }

    /// An open end gives way to another date, which it would hide: "after 2010 but
    /// before the last 5 years".
    static func lastNYears(_ words: [String], besideOtherDate: Bool) -> SearchPlan.RelativeDate? {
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
    static func joinsLastYearToThis(_ words: [String]) -> Bool {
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
