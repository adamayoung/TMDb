//
//  TitleNumber.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

/// The numbers from 1 to 39 as titles spell them, in digits or Roman numerals:
/// "Rocky 2" for "Rocky II", "Die Hard II" for "Die Hard 2".
///
/// The range stops at 39 so that only the letters I, V and X are involved. L, C, D
/// and M would turn words such as "mix" and "CD" into numbers.
///
/// The first word of a title, after any "the", "a" or "an", is never read as a
/// Roman numeral. That keeps "X", "I, Robot" and "V for Vendetta" apart from "10",
/// "1 Robot" and "5 for Vendetta".
enum TitleNumber {

    /// The words of a title, already lowercased and without punctuation, with each
    /// Roman numeral after the first word written in digits.
    static func writingNumeralsAsDigits(in words: [String]) -> [String] {
        mapWordsAfterFirst(words) { digitsByNumeral[$0] ?? $0 }
    }

    /// The title with each number after the first word in its other spelling, or
    /// `nil` when it has none.
    static func respelling(_ title: String) -> String? {
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        let respelled = mapWordsAfterFirst(words) { word in
            let number = word.trimmingCharacters(in: .alphanumerics.inverted)
            guard let otherSpelling = digitsByNumeral[number.lowercased()] ?? numeralsByDigits[number] else {
                return word
            }
            return word.replacingOccurrences(of: number, with: otherSpelling)
        }
        return respelled == words ? nil : respelled.joined(separator: " ")
    }

    private static func mapWordsAfterFirst(
        _ words: [String],
        _ transform: (String) -> String
    ) -> [String] {
        guard let first = words.firstIndex(where: { !SearchPlanLexicon.articles.contains($0.lowercased()) }) else {
            return words
        }
        return words[...first] + words[(first + 1)...].map(transform)
    }

    private static let numerals: [String] = {
        let units = ["", "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix"]
        return ["", "x", "xx", "xxx"].flatMap { tens in units.map { tens + $0 } }
    }()

    private static let digitsByNumeral = Dictionary(
        uniqueKeysWithValues: numerals.enumerated().dropFirst().map { ($1, String($0)) }
    )

    private static let numeralsByDigits = Dictionary(
        uniqueKeysWithValues: numerals.enumerated().dropFirst().map { (String($0), $1.uppercased()) }
    )

}
