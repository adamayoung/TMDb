//
//  SearchPlanLexicon+EnglishPhrasing.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The words around a title or name that show a prompt is in English, whatever
/// language the title or name itself is in.
///
extension SearchPlanLexicon {

    /// Whether the prompt asks its question with a phrase the planner knows:
    /// "cast of La vita è bella", "movies with Penélope Cruz".
    static func hasEnglishLead(_ prompt: String) -> Bool {
        let text = normalize(prompt)
        return !titleLeads(in: text).isEmpty || hasPersonLead(text)
    }

    /// The "movies" or "films" that ends a prompt such as "Meg Ryan films from the
    /// 90s", or `nil` when it ends another way.
    ///
    /// The word before it must have a capital, as names do, so "reparto de Night at
    /// the Movies" does not count. The singular does not count either, because titles
    /// end in it ("reparto de Scary Movie").
    static func pluralAfterName(_ prompt: String) -> String? {
        let words = prompt.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: edgePunctuation) }
            .prefix { !isSlotStart(normalize($0)) }
        guard let last = words.last?.lowercased(), ["movies", "films"].contains(last),
              words.dropLast().last?.first?.isUppercase == true
        else {
            return nil
        }
        return last
    }

}
