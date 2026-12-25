//
//  TitleNumber.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

/// Numbers as titles spell them, in digits, words or Roman numerals: "Ocean's 11"
/// for "Ocean's Eleven", "Rocky 2" for "Rocky II", "Rocky Two" for either.
///
/// Words are read from 1 to 99. Roman numerals stop at 39 so that only the letters
/// I, V and X are involved: L, C, D and M would turn words such as "mix" and "CD"
/// into numbers.
///
/// The first word of a title, after any "the", "a" or "an", is never read as a
/// Roman numeral. That keeps "X", "I, Robot" and "V for Vendetta" apart from "10",
/// "1 Robot" and "5 for Vendetta". A number word there is read ("7 Samurai" is
/// "Seven Samurai") unless it is the whole title, because "Nine" and "9" are
/// different films.
enum TitleNumber {

    /// The words of a title with each number written in digits, unless the number is
    /// the whole title.
    static func writingNumbersAsDigits(in words: [String]) -> [String] {
        writingAsDigits(words, includingNumerals: true)
    }

    /// Whether a title is a number and nothing else, apart from "the", "a" or "an".
    static func isOnlyNumber(_ words: [String]) -> Bool {
        let separatedWords = separatingNumbers(in: words)
        guard let first = firstSignificantIndex(in: separatedWords), first == separatedWords.count - 1 else {
            return false
        }
        let word = key(for: separatedWords[first])
        return Int(word) != nil || digitsByWord[word] != nil
    }

    /// The title with its number words in digits, then its Roman numerals in digits
    /// too, then every number in Roman numerals, leaving out a spelling that changes
    /// nothing. The first keeps the "I" of "Before I Turn Thirty". Digits come first
    /// because more titles use them.
    ///
    /// A digit is not respelled as a word: TMDb's search for "Ocean's 11" already
    /// returns "Ocean's Eleven".
    static func respellings(of title: String) -> [String] {
        let typedWords = title.split(whereSeparator: \.isWhitespace).map(String.init)
        let wordsInDigits = writingAsDigits(typedWords, includingNumerals: false)
        let allInDigits = writingAsDigits(typedWords, includingNumerals: true)
        guard let first = firstSignificantIndex(in: allInDigits) else {
            return []
        }
        let allInNumerals = allInDigits.enumerated().map { index, word in
            index > first ? replacingNumber(in: word) { numeralsByDigits[$0] } : word
        }

        var spellings = [typedWords.joined(separator: " ")]
        for spelling in [wordsInDigits, allInDigits, allInNumerals].map({ $0.joined(separator: " ") })
            where !spellings.contains(where: { $0.caseInsensitiveCompare(spelling) == .orderedSame }) {
            spellings.append(spelling)
        }
        return Array(spellings.dropFirst())
    }

    private static func writingAsDigits(_ words: [String], includingNumerals: Bool) -> [String] {
        let separatedWords = separatingNumbers(in: words)
        guard let first = firstSignificantIndex(in: separatedWords), first < separatedWords.count - 1 else {
            return words
        }
        return separatedWords.enumerated().map { index, word in
            replacingNumber(in: word) { number in
                digitsByWord[number] ?? (includingNumerals && index > first ? digitsByNumeral[number] : nil)
            }
        }
    }

    private static func firstSignificantIndex(in words: [String]) -> Int? {
        words.firstIndex { !SearchPlanLexicon.articles.contains($0.lowercased()) }
    }

    /// Makes each spelled-out number one word of its own: "Forty-Year-Old" becomes
    /// "Forty", "Year" and "Old", and "Twenty One" becomes "Twenty-One".
    private static func separatingNumbers(in words: [String]) -> [String] {
        words
            .flatMap { word in
                let parts = word.split(separator: "-").map(String.init)
                return parts.contains { digitsByWord[key(for: $0)] != nil } ? parts : [word]
            }
            .reduce(into: []) { joined, word in
                if let last = joined.last, tens.contains(last.lowercased()), units.contains(key(for: word)) {
                    joined[joined.count - 1] = "\(last)-\(word)"
                } else {
                    joined.append(word)
                }
            }
    }

    /// Replaces the number in a word, leaving the punctuation around it.
    private static func replacingNumber(in word: String, with spelling: (String) -> String?) -> String {
        guard let replacement = spelling(key(for: word)) else {
            return word
        }
        let number = word.trimmingCharacters(in: .alphanumerics.inverted)
        return word.replacingOccurrences(of: number, with: replacement)
    }

    /// The form a word has in the tables below: "Twenty-One," is "twentyone".
    private static func key(for word: String) -> String {
        word.trimmingCharacters(in: .alphanumerics.inverted)
            .replacingOccurrences(of: "-", with: "")
            .lowercased()
    }

}

// MARK: - Spellings

extension TitleNumber {

    private static let units = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]

    private static let teens = [
        "ten", "eleven", "twelve", "thirteen", "fourteen",
        "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"
    ]

    private static let tens = ["twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]

    private static let digitsByWord: [String: String] = {
        let compounds = tens.flatMap { ten in [ten] + units.map { ten + $0 } }
        let words = units + teens + compounds
        return Dictionary(uniqueKeysWithValues: words.enumerated().map { ($1, String($0 + 1)) })
    }()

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
