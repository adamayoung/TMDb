//
//  TrailingSlotClause.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Recognises a date, runtime or rating clause at the end of a title prompt.
///
/// Words such as "in" and "from" often belong to a title ("Once Upon a Time in
/// Hollywood"), so a marker word counts only when what follows it is a value.
///
enum TrailingSlotClause {

    private static let dateMarkers: Set = ["from", "in", "since", "before", "after", "during"]

    private static let spelledDecades: Set = [
        "twenties", "thirties", "forties", "fifties", "sixties", "seventies", "eighties", "nineties", "noughties"
    ]

    private static let certifications: Set = ["g", "pg", "r", "nc"]

    private static let ratingComparisons: Set = ["above", "over", "at"]

    ///
    /// Whether normalized text begins with a slot clause.
    ///
    /// A bare year ("Blade Runner 2049") is not a clause, because the text alone
    /// cannot say whether it belongs to the title. The executor settles that by
    /// searching. A bare decade is one only when nothing follows it, so "That '70s
    /// Show" stays whole.
    ///
    static func begins(_ text: String) -> Bool {
        begins(text.split(separator: " ").map(String.init)[...])
    }

    private static func begins(_ words: ArraySlice<String>) -> Bool {
        guard let first = words.first else {
            return false
        }

        let rest = words.dropFirst()
        switch first {
        case _ where dateMarkers.contains(first):
            return beginsWithDate(rest)

        case "released":
            return rest.first == "recently" || begins(rest) || beginsWithDate(rest)

        case "between":
            let range = Array(rest.prefix(3))
            return range.count == 3 && range[1] == "and"
                && SearchPlanLexicon.isYear(range[0]) && SearchPlanLexicon.isYear(range[2])

        case "under", "over":
            return beginsWithDuration(rest)

        case "less":
            return rest.first == "than" && beginsWithDuration(rest.dropFirst())

        case "rated":
            return rest.first.map {
                certifications.contains($0) || ratingComparisons.contains($0) || Double($0) != nil
            } ?? false

        default:
            return rest.isEmpty && SearchPlanLexicon.isDecade(first)
        }
    }

    /// "the early 90s", "1995", "the last 5 years", "this year", "the eighties".
    private static func beginsWithDate(_ words: ArraySlice<String>) -> Bool {
        let words = words
            .drop { $0 == "the" }
            .drop { ["early", "mid", "late"].contains($0) }
        guard let first = words.first else {
            return false
        }
        if ["last", "past", "this", "recent"].contains(first) {
            return words.dropFirst().prefix(2).contains { $0.hasPrefix("year") || $0.hasPrefix("decade") }
        }
        return SearchPlanLexicon.isYear(first) || SearchPlanLexicon.isDecade(first) || spelledDecades.contains(first)
    }

    /// "90 minutes", "two hours", "an hour".
    private static func beginsWithDuration(_ words: ArraySlice<String>) -> Bool {
        guard let value = words.first, let unit = words.dropFirst().first else {
            return false
        }
        return (Int(value) != nil || RuntimeRatingParser.wordNumbers[value] != nil)
            && (unit.hasPrefix("hour") || unit.hasPrefix("min"))
    }

}
