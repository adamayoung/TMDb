//
//  RuntimeRatingParser.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Parses runtime and minimum-rating slots from a normalized prompt.
///
enum RuntimeRatingParser {

    static let wordNumbers = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
        "seven": 7, "eight": 8, "nine": 9, "ten": 10, "fifteen": 15, "twenty": 20
    ]

    /// A count written in digits or as a word.
    static func number(_ word: String) -> Int? {
        Int(word) ?? wordNumbers[word]
    }

}

// MARK: - Runtimes

extension RuntimeRatingParser {

    /// The shortest and longest runtimes a prompt accepts, in minutes.
    struct RuntimeBounds: Equatable {

        var min: Int?
        var max: Int?

        var isEmpty: Bool {
            min == nil && max == nil
        }

    }

    /// Which side of a duration a comparison accepts.
    private enum Comparison {

        case moreThan
        case atLeast
        case atMost

        /// What it means with "no" or "not" in front of it.
        var negated: Comparison {
            self == .atMost ? .atLeast : .atMost
        }

        func bounds(_ minutes: Int) -> RuntimeBounds {
            switch self {
            case .moreThan: RuntimeBounds(min: minutes + 1)
            case .atLeast: RuntimeBounds(min: minutes)
            case .atMost: RuntimeBounds(max: minutes)
            }
        }

    }

    private static let runtimeLeads: [(words: [String], comparison: Comparison)] = [
        (["over"], .moreThan), (["above"], .moreThan), (["more", "than"], .moreThan), (["longer", "than"], .moreThan),
        (["at", "least"], .atLeast), (["minimum"], .atLeast), (["minimum", "of"], .atLeast),
        (["under"], .atMost), (["below"], .atMost), (["less", "than"], .atMost), (["shorter", "than"], .atMost),
        (["at", "most"], .atMost), (["up", "to"], .atMost), (["max"], .atMost), (["maximum"], .atMost),
        (["maximum", "of"], .atMost)
    ]

    private static let runtimeTails: [(words: [String], comparison: Comparison)] = [
        (["or", "more"], .atLeast), (["or", "longer"], .atLeast), (["or", "over"], .atLeast), (["minimum"], .atLeast),
        (["or", "less"], .atMost), (["or", "under"], .atMost), (["or", "shorter"], .atMost),
        (["max"], .atMost), (["maximum"], .atMost)
    ]

    /// The runtimes a prompt asks for. Each comparison is read whole before the
    /// search moves on, so "no longer than" is not also read as "longer than".
    static func runtime(_ normalized: String) -> RuntimeBounds {
        var words = splittingUnits(normalized.split(separator: " ").map(String.init)[...])[...]
        var runtime = RuntimeBounds()
        while !words.isEmpty {
            guard let clause = runtimeClause(at: words) else {
                words = words.dropFirst()
                continue
            }
            runtime.min = runtime.min ?? clause.bounds.min
            runtime.max = runtime.max ?? clause.bounds.max
            words = words.dropFirst(clause.length)
        }
        return runtime
    }

    /// Whether `words` begin with a runtime: "over 2 hours", "90 minutes or less",
    /// "between 90 minutes and 2 hours".
    static func beginsWithRuntime(_ words: ArraySlice<String>) -> Bool {
        runtimeClause(at: splittingUnits(words)[...]) != nil
    }

    private static func runtimeClause(at words: ArraySlice<String>) -> (bounds: RuntimeBounds, length: Int)? {
        let isNegated = words.first.map(isNegation) == true
        let compared = isNegated ? words.dropFirst().drop { $0 == "much" } : words
        for lead in runtimeLeads where compared.starts(with: lead.words) {
            let rest = compared.dropFirst(lead.words.count)
            if let duration = duration(at: rest) {
                let comparison = isNegated ? lead.comparison.negated : lead.comparison
                return (comparison.bounds(duration.minutes), rest.startIndex - words.startIndex + duration.length)
            }
        }
        if words.first == "between" {
            return range(at: words.dropFirst()).map { ($0.bounds, $0.length + 1) }
        }
        guard let duration = duration(at: words) else {
            return nil
        }
        let rest = words.dropFirst(duration.length).drop { $0 == "long" }
        return runtimeTails.first { rest.starts(with: $0.words) }.map { tail in
            (tail.comparison.bounds(duration.minutes), rest.startIndex - words.startIndex + tail.words.count)
        }
    }

    /// "no longer than", "not over", "aren't under", "nothing below".
    private static func isNegation(_ word: String) -> Bool {
        ["no", "not", "nothing", "never"].contains(word) || word.hasSuffix("n't")
    }

    /// Reads "90 minutes and 2 hours" and "90 and 120 minutes".
    private static func range(at words: ArraySlice<String>) -> (bounds: RuntimeBounds, length: Int)? {
        // "an hour and a half and 2 hours" has two places to split, and only at the
        // right one is what comes before it a whole duration.
        for index in words.indices.reversed() where words[index] == "and" {
            let (first, second) = (words[..<index], words[(index + 1)...])
            guard let upper = duration(at: second) else {
                continue
            }
            // "90 and 120 minutes" gives the unit once, for both.
            let unit = second.first { hourUnits.contains($0) || minuteUnits.contains($0) }
            let lower = duration(at: first) ?? duration(at: first + [unit].compactMap(\.self))
            guard let lower, lower.length >= first.count else {
                continue
            }
            let minutes = [lower.minutes, upper.minutes]
            return (RuntimeBounds(min: minutes.min(), max: minutes.max()), first.count + 1 + upper.length)
        }
        return nil
    }

}

// MARK: - Durations

extension RuntimeRatingParser {

    private static let hourUnits: Set = ["hour", "hours", "hr", "hrs", "h"]
    private static let minuteUnits: Set = ["minute", "minutes", "min", "mins", "m"]

    /// The longest duration a prompt can sensibly mean, in hours. It also keeps
    /// "inf" and "1e99", which parse as numbers, out of the arithmetic.
    private static let longestHours = 100.0

    ///
    /// Reads a duration in minutes from the start of `words`, and how many of them
    /// it takes up.
    ///
    /// Covers "90 minutes", "2 hrs", "2 h", "1.5 hours", "an hour and a half", "two
    /// and a half hours" and "2 hours 30 minutes".
    ///
    private static func duration(at words: ArraySlice<String>) -> (minutes: Int, length: Int)? {
        var rest = words
        func length() -> Int {
            words.count - rest.count
        }

        guard let first = rest.popFirst(),
              let value = Double(first) ?? wordNumbers[first].map(Double.init),
              value > 0, value <= longestHours * 60
        else {
            return nil
        }

        let hasLeadingHalf = rest.starts(with: ["and", "a", "half"])
        if hasLeadingHalf {
            rest = rest.dropFirst(3)
        }
        guard let unit = rest.popFirst() else {
            return nil
        }
        if minuteUnits.contains(unit) {
            return hasLeadingHalf ? nil : (Int(value.rounded()), length())
        }
        guard hourUnits.contains(unit), value <= longestHours else {
            return nil
        }

        let minutes = value * 60 + (hasLeadingHalf ? 30 : 0)
        let extra = rest.first == "and" ? rest.dropFirst() : rest
        if extra.starts(with: ["a", "half"]) {
            rest = extra.dropFirst(2)
            return (Int(minutes.rounded()) + 30, length())
        }
        if let extraMinutes = extra.first.flatMap(Int.init), (1 ..< 60).contains(extraMinutes),
           let extraUnit = extra.dropFirst().first, minuteUnits.contains(extraUnit) {
            rest = extra.dropFirst(2)
            return (Int(minutes.rounded()) + extraMinutes, length())
        }
        return (Int(minutes.rounded()), length())
    }

    /// Separates a number from a unit written against it: "2h", "90min".
    private static func splittingUnits(_ words: ArraySlice<String>) -> [String] {
        words.flatMap { word -> [String] in
            let digits = word.prefix { $0.isNumber || $0 == "." }
            let unit = String(word.dropFirst(digits.count))
            guard !digits.isEmpty, hourUnits.contains(unit) || minuteUnits.contains(unit) else {
                return [word]
            }
            return [String(digits), unit]
        }
    }

}

// MARK: - Ratings

extension RuntimeRatingParser {

    static func minRating(_ normalized: String) -> Double? {
        if let rating = numericRating(normalized) {
            return rating
        }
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

    /// The minimum rating a prompt gives as a number: "rated over 8", "rated 7 or
    /// higher", "with a rating above 7.5".
    static func numericRating(_ normalized: String) -> Double? {
        let words = normalized.split(separator: " ").map(String.init)
        return words.indices.lazy.compactMap { index in
            // "top rated 10 movies" asks for ten of them.
            let isCount = index > 0 && ["top", "best", "highly", "well"].contains(words[index - 1])
            return rating(at: words[index...], needsComparison: isCount)
        }.first
    }

    /// Whether `words` begin with a numeric rating, with or without the "with a"
    /// that may come before it.
    static func beginsWithRating(_ words: ArraySlice<String>) -> Bool {
        let cue = words.starts(with: ["with"]) ? words.dropFirst() : words
        return rating(at: cue.starts(with: ["a"]) ? cue.dropFirst() : cue) != nil
    }

    private static let ratingLeads = [
        ["over"], ["above"], ["at", "least"], ["minimum"],
        ["more", "than"], ["higher", "than"], ["greater", "than"], ["better", "than"],
        ["no", "less", "than"], ["no", "lower", "than"]
    ]

    private static let ratingTails = [
        ["or", "higher"], ["or", "above"], ["or", "more"], ["or", "over"], ["or", "better"],
        ["and", "above"], ["and", "over"], ["and", "up"]
    ]

    private static let ratingCeilingTails = [
        ["or", "lower"], ["or", "below"], ["or", "less"], ["or", "under"], ["or", "worse"],
        ["and", "below"], ["and", "under"], ["max"], ["maximum"]
    ]

    private static func rating(at words: ArraySlice<String>, needsComparison: Bool = false) -> Double? {
        guard let cue = words.first, ["rated", "rating", "ratings", "score", "scores"].contains(cue) else {
            return nil
        }
        var rest = words.dropFirst().drop { $0 == "of" }
        let lead = ratingLeads.first { rest.starts(with: $0) }
        rest = rest.dropFirst(lead?.count ?? 0)

        // "The Score over 2 hours" gives a runtime.
        guard duration(at: splittingUnits(rest.prefix(8))[...]) == nil, let number = rest.popFirst(),
              let value = ratingNumber(number)
        else {
            return nil
        }
        var scale: String?
        if rest.starts(with: ["out", "of"]) {
            rest = rest.dropFirst(2)
            scale = rest.popFirst()
        } else if let word = rest.first, ["5", "10"].contains(word) {
            // "8/10" is two words once it is normalized.
            scale = rest.popFirst()
        }
        // "4 stars" may be out of five or ten.
        if let word = rest.first, ["star", "stars"].contains(word) {
            guard value > 5 || scale != nil else {
                return nil
            }
            rest = rest.dropFirst()
        }
        let isCompared = lead != nil || number.hasSuffix("+") || ratingTails.contains { rest.starts(with: $0) }
        // "rated 8" is a rating, and the 2 in "The Score 2" is not.
        guard isCompared || (cue == "rated" && !needsComparison),
              !ratingCeilingTails.contains(where: { rest.starts(with: $0) })
        else {
            return nil
        }
        switch scale {
        case nil, "10": return value
        case "5": return value <= 5 ? value * 2 : nil
        default: return nil
        }
    }

    private static func ratingNumber(_ word: String) -> Double? {
        let digits = word.hasSuffix("+") ? String(word.dropLast()) : word
        let value = Double(digits) ?? (["a", "an"].contains(word) ? nil : wordNumbers[word].map(Double.init))
        return value.flatMap { $0 > 0 && $0 <= 10 ? $0 : nil }
    }

}
