//
//  ListRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Tells the words that ask for titles from those in one, such as "Popular Mechanics
/// for Kids".
///
enum ListRequest {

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

    /// Phrases in which "with" says who likes something, not who is in it: "movies
    /// popular with teenagers".
    static let audiencePhrases = ["popular with", "popular among", "trending with", "trending among"]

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

    // MARK: - Removing the list words

    private static func parts(_ text: String) -> [String] {
        SearchPlanLexicon.normalize(text).split(separator: " ").map(String.init)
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

}
