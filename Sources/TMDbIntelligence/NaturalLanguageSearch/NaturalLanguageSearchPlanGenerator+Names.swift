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

    /// The words in front of "movies" that may be a name although nothing says so: "tom
    /// hanks", and "time travel" too. One word is more likely a description.
    static func uncertainName(prompt: String, normalized: String) -> String? {
        wordsBeforeSuffix(prompt: prompt, normalized: normalized)
            .map(TitleExtractor.droppingArticleBeforeRequest)
            .flatMap { TitleExtractor.droppingRequestWords($0).contains(" ") ? $0 : nil }
    }

    /// The nationality in front of "movies", as in "the best French films".
    static func origin(prompt: String, normalized: String) -> SearchPlanLexicon.Origin? {
        wordsBeforeSuffix(prompt: prompt, normalized: normalized)
            .map(TitleExtractor.droppingArticleBeforeRequest)
            .map(TitleExtractor.droppingRequestWords)
            .flatMap(SearchPlanLexicon.origin)
    }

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
