//
//  DateComparison.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Which side of a date a prompt asks for. "Since" and "until" have the date in them.
///
enum DateComparison {

    case after, since, before, until

    private static let phrases: [(phrases: Set<String>, comparison: DateComparison)] = [
        (["after", "post", "newer than", "later than"], .after),
        (["since"], .since),
        (["before", "pre", "older than", "earlier than", "prior to"], .before),
        (["until", "till", "through", "thru", "up to"], .until)
    ]

    ///
    /// Reads the words in front of a date, or gives `nil` when they do not compare
    /// with it.
    ///
    /// "No older than" is "since" and "no later than" is "until". "No" on its own
    /// turns nothing round, because it can end a title: "Dr. No before 1970".
    ///
    /// - Parameters:
    ///   - index: Where the date begins in `words`.
    ///   - words: The words of a normalized prompt.
    ///
    init?(before index: Int, in words: [String]) {
        var leading = words[..<index]
        if leading.last == "the" {
            leading = leading.dropLast()
        }
        for length in 1 ... 2 {
            let phrase = leading.suffix(length).joined(separator: " ")
            guard let comparison = Self.phrases.first(where: { $0.phrases.contains(phrase) })?.comparison else {
                continue
            }
            let negation = leading.dropLast(length).last
            self = negation == "not" || (negation == "no" && length == 2) ? comparison.negated : comparison
            return
        }
        return nil
    }

    private var negated: DateComparison {
        switch self {
        case .after: .until
        case .before: .since
        case .since, .until: self
        }
    }

}
