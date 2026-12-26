//
//  NumberedTitle.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

/// A typed title that asks for a later film of a series by its number: "Thor 3",
/// "Shrek III".
///
/// Many sequels have no number in their own title, so nothing in "Thor: Ragnarok"
/// says it is the third film. What can be told is that "Thor" and "Shrek 2" are not.
struct NumberedTitle {

    /// What a search result is to the typed title.
    enum Relation {
        /// Begins with the series' title, so it may be the film asked for: "Thor:
        /// Ragnarok" for "Thor 3".
        case sameSeries

        /// The series' title alone, or followed by another number: "Thor" for "Thor 3",
        /// "Shrek 2" for "Shrek 3".
        case differentFilm

        case unrelated
    }

    private let series: String
    private let number: Int

    /// Fails unless the title ends in a number from 2 to 99 with words before it.
    /// "Thor 1" is the first film, and a year ("Dune 1984") is a release date.
    init?(_ title: String) {
        let words = Self.significantWords(in: title)
        guard words.count > 1, let last = words.last, let number = Int(last), Self.numbers.contains(number) else {
            return nil
        }
        self.series = words.dropLast().joined()
        self.number = number
    }

    func relation(to title: String) -> Relation {
        let words = Self.significantWords(in: title)
        var leadingWords = ""
        for (index, word) in words.enumerated() {
            leadingWords += word
            guard series.hasPrefix(leadingWords) else {
                return .unrelated
            }
            if leadingWords == series {
                return isDifferentFilm(followedBy: words.dropFirst(index + 1).first) ? .differentFilm : .sameSeries
            }
        }
        return .unrelated
    }

    private func isDifferentFilm(followedBy word: String?) -> Bool {
        guard let word else {
            return true
        }
        guard let otherNumber = Int(word) else {
            return false
        }
        return otherNumber != number && otherNumber <= Self.numbers.upperBound
    }

    private static let numbers = 2 ... 99

    private static func significantWords(in title: String) -> [String] {
        let words = TitleNumber.writingNumbersAsDigits(in: TitleMatch.words(in: title))
        return TitleMatch.droppingArticles(from: words).map { $0.filter { $0 != "-" } }
    }

}
