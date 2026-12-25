//
//  RuntimeRatingParser.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Parses runtime ceiling and minimum-rating slots from a normalized prompt.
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

    static func runtimeMaxMinutes(_ normalized: String) -> Int? {
        let words = normalized.split(separator: " ").map(String.init)
        for index in words.indices {
            guard let lead = ceilingLeads.first(where: { words[index...].starts(with: $0) }) else {
                continue
            }
            if let minutes = minutes(at: words[(index + lead.count)...]) {
                return minutes
            }
        }
        return trailingCeiling(in: words)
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

// MARK: - Durations

extension RuntimeRatingParser {

    private static let ceilingLeads = [
        ["under"], ["below"], ["less", "than"], ["shorter", "than"],
        ["no", "longer", "than"], ["no", "more", "than"], ["at", "most"], ["up", "to"], ["max"], ["maximum"]
    ]

    private static let ceilingTails = [
        ["or", "less"], ["or", "under"], ["or", "shorter"], ["max"], ["maximum"]
    ]

    private static let hourUnits: Set = ["hour", "hours", "hr", "hrs", "h"]
    private static let minuteUnits: Set = ["minute", "minutes", "min", "mins", "m"]

    /// The longest duration a prompt can sensibly mean, in hours. It also keeps
    /// "inf" and "1e99", which parse as numbers, out of the arithmetic.
    private static let longestHours = 100.0

    /// The duration in front of a closing "or less": "90 minutes or less".
    private static func trailingCeiling(in words: [String]) -> Int? {
        for index in words.indices where ceilingTails.contains(where: { words[index...].starts(with: $0) }) {
            let leading = words[..<index].suffix(6)
            if let minutes = leading.indices.lazy.compactMap({ minutes(at: leading[$0...]) }).first {
                return minutes
            }
        }
        return nil
    }

    ///
    /// Reads a duration in minutes from the start of `words`.
    ///
    /// Covers "90 minutes", "2 hrs", "2h", "1.5 hours", "an hour and a half", "two
    /// and a half hours" and "2 hours 30 minutes".
    ///
    static func minutes(at words: ArraySlice<String>) -> Int? {
        var words = splittingUnits(words.prefix(8))[...]
        guard let first = words.popFirst(),
              let value = Double(first) ?? wordNumbers[first].map(Double.init),
              value > 0, value <= longestHours * 60
        else {
            return nil
        }

        let hasLeadingHalf = words.starts(with: ["and", "a", "half"])
        if hasLeadingHalf {
            words = words.dropFirst(3)
        }
        guard let unit = words.popFirst() else {
            return nil
        }
        if minuteUnits.contains(unit) {
            return hasLeadingHalf ? nil : Int(value.rounded())
        }
        guard hourUnits.contains(unit), value <= longestHours else {
            return nil
        }

        var minutes = value * 60 + (hasLeadingHalf ? 30 : 0)
        if words.first == "and" {
            words = words.dropFirst()
        }
        if words.starts(with: ["a", "half"]) {
            minutes += 30
        } else if let extra = words.first.flatMap(Int.init), (1 ..< 60).contains(extra),
                  let extraUnit = words.dropFirst().first, minuteUnits.contains(extraUnit) {
            minutes += Double(extra)
        }
        return Int(minutes.rounded())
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
