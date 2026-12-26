//
//  SearchPlanLexicon+EnglishPhrasing.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Separates the words that show which language a prompt is in from a title or
/// name, which can be in any language.
///
extension SearchPlanLexicon {

    /// The words a prompt asks its question with, without the title or name it asks
    /// about: "show me the cast of" in "show me the cast of La vita è bella". `nil`
    /// when the prompt has no phrase that a title or name follows, and does not end
    /// in one that comes after a title: "cast" in "La vita è bella cast".
    ///
    /// The words before the phrase are included, because they show when the phrase
    /// is not English after all: "wie was de producer of regisseur van Titanic".
    static func questionWords(in prompt: String) -> String? {
        let text = normalize(prompt)
        if let personLead = byPersonPrefixes.first(where: { text.hasPrefix($0) }) {
            return personLead
        }
        if let words = requestWords(in: prompt) {
            return words
        }
        let leads = titleLeads(in: text)
        guard !leads.isEmpty else {
            return ClosingQuestion(prompt)?.question
        }
        return TitleExtractor.extract(from: prompt, strippingLeads: leads).context
    }

    /// The words around the names in a request such as "Penélope Cruz movies directed by
    /// Pedro Almodóvar", when there are enough of them to tell the language. "Films"
    /// alone is Dutch as well.
    private static func requestWords(in prompt: String) -> String? {
        guard let request = TitleRequest(prompt), !request.names.isEmpty else {
            return nil
        }
        let hasPhrase = request.names.contains { $0.relation != .any }
        return hasPhrase || request.ownWords.split(separator: " ").count > 2 ? request.ownWords : nil
    }

    /// Whether a prompt is a name followed by "movies" or "films", such as "Meg Ryan
    /// films from the 90s".
    ///
    /// Every word of the name needs a capital, so "die besten Disney Movies" does not
    /// count. The singular does not either, because titles end in it ("Scary Movie").
    static func isNameBeforePlural(_ prompt: String) -> Bool {
        let words = TitleExtractor.droppingRequestWords(prompt)
            .split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: edgePunctuation) }
            .prefix { !isSlotStart(normalize($0)) }
        guard let last = words.last?.lowercased(), ["movies", "films"].contains(last) else {
            return false
        }
        let name = words.dropLast()
        return !name.isEmpty && name.allSatisfy { $0.first?.isUppercase == true }
    }

}
