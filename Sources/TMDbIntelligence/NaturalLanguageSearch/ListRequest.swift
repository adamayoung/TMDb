//
//  ListRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Reads what a prompt asks for besides its list word, such as Tom Hanks in
/// "popular movies with Tom Hanks", or the title "Popular Mechanics for Kids".
///
enum ListRequest {

    /// The prompt as it would be without its list words, when what is left asks
    /// for a person's films or those of a nationality: "movies with Tom Hanks", "Tom
    /// Hanks movies", "French movies". Nil when it does not, and when the prompt has
    /// no list word.
    static func personPrompt(in prompt: String) -> String? {
        let text = SearchPlanLexicon.normalize(prompt)
        guard SearchPlanLexicon.listKind(in: text) != nil, SearchPlanLexicon.titleLeads(in: text).isEmpty,
              !SearchPlanLexicon.contains(text, anyOf: audiencePhrases)
        else {
            return nil
        }

        let request = joiningLeadToMediaWord(droppingListWords(from: prompt))
        let normalized = SearchPlanLexicon.normalize(request)
        if SearchPlanLexicon.contains(normalized, anyOf: SearchPlanLexicon.filmographyLeads) {
            return request
        }
        if NaturalLanguageSearchPlanGenerator.origin(prompt: request, normalized: normalized) != nil {
            return request
        }
        if let credited = CreditedPeople(request) {
            return (credited.people + credited.crew.map(\.name)).contains(where: mayBeName) ? request : nil
        }
        let names = NaturalLanguageSearchPlanGenerator.structuralPeople(prompt: request, normalized: normalized)
        return names.contains(where: mayBeName) ? request : nil
    }

    /// Whether a prompt with a list word may be a title that contains it, such as
    /// "Popular Mechanics". A prompt that asks for movies, shows or people is not,
    /// and neither is one with nothing in it but the words of a request.
    static func mayBeTitle(_ prompt: String) -> Bool {
        let words = removingListPhrases(from: prompt).words.flatMap(parts)
        return !words.contains(where: requestedNouns.contains) && !words.allSatisfy(isRequestWord)
    }

    // MARK: - Vocabulary

    /// What a list can be of. One of these says that the prompt is a request.
    private static let requestedNouns: Set = [
        "movies", "films", "shows", "series", "sitcoms",
        "people", "actor", "actors", "actress", "actresses", "director", "directors"
    ]

    private static let mediaWords: Set = [
        "movie", "movies", "film", "films", "show", "shows", "series", "sitcom", "sitcoms",
        "tv", "television", "cinema", "cinemas", "theater", "theaters", "theatre", "theatres"
    ]

    /// What can be left at the end once a list word is taken out: "movies that are",
    /// "right now". Whole phrases, because a name can end in one of their words, as
    /// in "Doris Day".
    private static let closingPhrases = [
        "right now", "now", "currently", "today", "tonight", "at the moment", "of all time", "ever",
        "this week", "this month", "this year", "of the week",
        "that", "which", "is", "are", "the", "and"
    ].map { $0.split(separator: " ").map(String.init) }

    /// Phrases in which "with" says who likes something, not who is in it: "movies
    /// popular with teenagers".
    private static let audiencePhrases = ["popular with", "popular among", "trending with", "trending among"]

    /// Words that join a list word to the rest of a prompt or say when.
    private static let connectives: Set = [
        "a", "an", "the", "that", "which", "and", "is", "are", "was", "were", "at", "in", "on", "of", "for",
        "right", "now", "currently", "today", "tonight", "ever", "all", "time", "moment",
        "this", "last", "past", "day", "week", "month", "year", "year's", "weekly", "most"
    ]

    private static let questionWords: Set = [
        "what", "what's", "whats", "who", "who's", "whos", "i", "want", "to", "us", "can", "you", "there",
        "really", "very", "super", "so", "quite", "pretty"
    ]

    /// Whether a word only asks for titles or joins the words that do: "show me", "the".
    static func isRequestWord(_ word: String) -> Bool {
        connectives.contains(word) || questionWords.contains(word) || mediaWords.contains(word)
            || TitleExtractor.requestWords.contains(word)
            || !word.contains { $0.isLetter || $0.isNumber }
    }

    /// Whether what the prompt's shape gives as a name can be one. "a twist" and
    /// "actors", as in "movies with popular actors", cannot.
    private static func mayBeName(_ name: String) -> Bool {
        guard let first = name.split(separator: " ").first, !SearchPlanLexicon.articles.contains(String(first)) else {
            return false
        }
        return !parts(name).allSatisfy { isRequestWord($0) || requestedNouns.contains($0) }
    }

    // MARK: - Removing the list words

    private static func parts(_ text: String) -> [String] {
        SearchPlanLexicon.normalize(text).split(separator: " ").map(String.init)
    }

    /// Removes the list words and the words that only served them: "What are the"
    /// in front of "most popular", "that are" in front of a closing "popular".
    private static func droppingListWords(from prompt: String) -> [String] {
        let (words, first) = removingListPhrases(from: prompt)
        // "movies" in "movies in cinemas with Tom Hanks" is what the lead needs, and
        // "show" in "show me popular movies" is a verb.
        let leading = parts(SearchPlanLexicon.droppingShowVerb(
            parts(words[..<first].joined(separator: " "))
                .joined(separator: " ")
        ))
        let onlyServesListWord = leading.allSatisfy { isRequestWord($0) && !mediaWords.contains($0) }
        let kept = onlyServesListWord ? Array(words[first...]) : words
        return droppingClosingPhrases(kept)
    }

    private static func droppingClosingPhrases(_ words: [String]) -> [String] {
        var words = words
        while let phrase = closingPhrases.first(where: { phrase in
            words.count >= phrase.count
                && words.suffix(phrase.count).map(SearchPlanLexicon.normalize).elementsEqual(phrase)
        }) {
            words.removeLast(phrase.count)
        }
        return words
    }

    /// The words of a prompt with its list phrases taken out, and how many of them
    /// came before the first phrase. "new releases" asks for movies by itself, so
    /// "movies" takes its place.
    private static func removingListPhrases(from prompt: String) -> (words: [String], first: Int) {
        let words = prompt.split(whereSeparator: \.isWhitespace).map(String.init)
        // "Top-rated" is one word of the prompt and two of the phrase.
        let numbered = words.enumerated().flatMap { index, word in parts(word).map { (index: index, text: $0) } }

        var remaining: [String?] = words
        var first: Int?
        var position = 0
        while position < numbered.count {
            let rest = numbered[position...]
            guard let phrase = SearchPlanLexicon.listPhrases.first(where: { rest.map(\.text).starts(with: $0) }) else {
                position += 1
                continue
            }
            for word in rest.prefix(phrase.count) {
                remaining[word.index] = nil
            }
            if phrase == ["new", "releases"] {
                remaining[numbered[position].index] = "movies"
            }
            first = first ?? numbered[position].index
            position += phrase.count
        }
        return (remaining.compactMap(\.self), first ?? 0)
    }

    private static func isMediaWord(_ word: String) -> Bool {
        mediaWords.contains(SearchPlanLexicon.normalize(word))
    }

    /// Takes out a date that comes between "movies" and "with", as in "movies from
    /// the 90s with Tom Hanks", so that the lead reads "movies with".
    private static func joiningLeadToMediaWord(_ words: [String]) -> String {
        let media = words.prefix(while: isMediaWord)
        let rest = words.dropFirst(media.count)
        guard !media.isEmpty,
              let lead = rest.firstIndex(where: { ["with", "starring", "featuring", "by"].contains($0.lowercased()) }),
              SearchPlanLexicon.trimmingTrailingSlots(SearchPlanLexicon.normalize(rest[..<lead].joined(separator: " ")))
                .split(separator: " ").allSatisfy({ connectives.contains(String($0)) })
        else {
            return words.joined(separator: " ")
        }
        return (media + words[lead...]).joined(separator: " ")
    }

}
