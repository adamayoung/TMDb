//
//  NaturalLanguageSearchPlanGenerator+Names.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The words in front of "movies", which may be a name or a nationality.
///
extension NaturalLanguageSearchPlanGenerator {

    /// The words in front of "movies", "films" or "shows", as typed. Nil when the
    /// prompt does not have that shape.
    static func wordsBeforeSuffix(prompt: String, normalized: String) -> String? {
        let prompt = SearchPlanLexicon.droppingLeadingYear(prompt)
        let core = SearchPlanLexicon.trimmingTrailingSlots(SearchPlanLexicon.droppingLeadingYear(normalized))
        for suffix in SearchPlanLexicon.byPersonSuffixes where core.hasSuffix(suffix) {
            guard let range = prompt.range(of: suffix, options: [.caseInsensitive, .backwards]) else {
                continue
            }
            return prompt[..<range.lowerBound].split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        return nil
    }

}
