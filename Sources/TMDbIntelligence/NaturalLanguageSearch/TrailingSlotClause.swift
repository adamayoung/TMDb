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

    private static let dateMarkers: Set = [
        "from", "in", "since", "before", "after", "during", "until", "till", "pre", "post"
    ]

    /// Markers that are two words: "newer than 2010", "prior to 1960".
    private static let comparisons: Set = ["newer", "older", "later", "earlier"]

    /// What can follow a year or decade to leave one end open: "2015 or later".
    private static let openEnds: Set = ["onwards", "onward", "or later", "or newer", "or earlier", "or older"]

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
        // "30 Minutes or Less" is a film, so a title only ends at "under 30 minutes".
        let isComparison = RuntimeRatingParser.number(first) == nil && RuntimeRatingParser.beginsWithRuntime(words)
        if isComparison || RuntimeRatingParser.beginsWithRating(words) {
            return true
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

        case _ where comparisons.contains(first):
            return rest.first == "than" && beginsWithDate(rest.dropFirst())

        case "prior":
            return rest.first == "to" && beginsWithDate(rest.dropFirst())

        case "up":
            return rest.first == "to" && beginsWithDate(rest.dropFirst())

        case "over":
            return beginsWithDate(rest)

        case "rated":
            return rest.first.map {
                certifications.contains($0) || ratingComparisons.contains($0) || Double($0) != nil
            } ?? false

        default:
            if SearchPlanLexicon.isDecade(first), rest.isEmpty {
                return true
            }
            return (SearchPlanLexicon.isYear(first) || SearchPlanLexicon.isDecade(first))
                && openEnds.contains(rest.joined(separator: " "))
        }
    }

    /// "the early 90s", "1995", "the last couple of years", "this year", "the eighties".
    private static func beginsWithDate(_ words: ArraySlice<String>) -> Bool {
        let words = words
            .drop { $0 == "the" }
            .drop { ["early", "mid", "late"].contains($0) }
        guard let first = words.first else {
            return false
        }
        // "Two years ago", "over 10 years ago" and "a few years ago".
        if zip(words.prefix(5), words.dropFirst()).contains(where: { $0.hasPrefix("year") && $1 == "ago" }) {
            return true
        }
        if ["last", "past", "this", "next", "recent"].contains(first) {
            return words.dropFirst().prefix(3).contains { $0.hasPrefix("year") || $0.hasPrefix("decade") }
        }
        return SearchPlanLexicon.isYear(first) || SearchPlanLexicon.isDecade(first)
            || SearchPlanLexicon.spelledDecades[first] != nil
    }

}
