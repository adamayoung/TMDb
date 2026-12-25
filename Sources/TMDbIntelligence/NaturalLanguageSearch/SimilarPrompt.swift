//
//  SimilarPrompt.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// What a prompt such as "movies like Inception" asks for.
///
struct SimilarPrompt: Equatable {

    /// The title the results should be like.
    let title: String

    /// The kind of title to return, which need not be the kind `title` is.
    let mediaType: SearchPlan.MediaType?

    /// The words that can hold a date for the results, normalized.
    let context: String

    /// Reads a prompt, or returns `nil` when it names no title, as in "more movies
    /// like that one".
    init?(_ prompt: String) {
        let (lead, rest) = TitleExtractor.splitting(prompt, afterLeads: SearchPlanLexicon.similarLeads)
        let (described, qualification) = Self.splittingQualification(rest)
        let extraction = TitleExtractor.extract(from: described, strippingLeads: [])

        var request = lead
        var title = extraction.title
        if Self.isPronoun(title) {
            guard let earlier = Self.titleNamed(before: lead) else {
                return nil
            }
            title = earlier.title
            request = earlier.request
        }
        guard !title.isEmpty else {
            return nil
        }

        self.title = title
        self.mediaType = Self.mediaType(in: request)
            ?? (extraction.isMarkedAsMovie ? .movie : Self.mediaType(in: extraction.context))
        // "but from the 90s" is a filter. Any other "but" only describes.
        let isFilter = TrailingSlotClause.begins(SearchPlanLexicon.normalize(qualification))
        self.context = SearchPlanLexicon.normalize(
            [request, extraction.context, isFilter ? qualification : ""].joined(separator: " ")
        )
    }

    /// The one kind of title some words mention. "Movies and shows" is neither.
    private static func mediaType(in words: String) -> SearchPlan.MediaType? {
        let text = SearchPlanLexicon.normalize(words)
        let mentionsMovies = SearchPlanLexicon.contains(text, anyOf: ["movie", "movies", "film", "films"])
        switch (mentionsMovies, SearchPlanLexicon.asksForTVSeries(text)) {
        case (true, false): return .movie
        case (false, true): return .tv
        default: return nil
        }
    }

}

// MARK: - But clauses

extension SimilarPrompt {

    /// Words that make "but" part of a title: "Nothing But Trouble", "Anyone But You".
    private static let wordsBeforeTitleBut: Set = [
        "nothing", "anything", "everything", "all", "none", "nobody", "anybody", "everybody", "anyone", "everyone"
    ]

    private static let comparatives: Set = [
        "more", "less", "better", "worse", "darker", "lighter", "shorter", "longer", "older", "newer", "younger",
        "smarter", "slower", "faster", "bigger", "smaller", "weirder", "sadder", "softer", "harder", "cooler"
    ]

    /// Whether a prompt with no "like" in it compares a title: "Die Hard but funnier".
    static func isComparison(_ prompt: String) -> Bool {
        let (title, qualification) = splittingQualification(prompt)
        let text = SearchPlanLexicon.normalize(title)
        guard let first = SearchPlanLexicon.normalize(qualification).split(separator: " ").first else {
            return false
        }
        return (comparatives.contains(String(first)) || first.hasSuffix("ier"))
            && !SearchPlanLexicon.hasDiscoverCue(text)
            && SearchPlanLexicon.mediaType(in: text) == nil
    }

    /// Splits at the "but" that starts a remark about the title. A capital makes it
    /// part of the title, as in "Gone But Not Forgotten".
    private static func splittingQualification(_ text: String) -> (title: String, qualification: String) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let split = words.indices.dropFirst().first { index in
            words[index] == "but"
                && !wordsBeforeTitleBut.contains(SearchPlanLexicon.normalize(words[index - 1]))
        }
        guard let split else {
            return (text, "")
        }
        return (words[..<split].joined(separator: " "), words[(split + 1)...].joined(separator: " "))
    }

}

// MARK: - A title named earlier

extension SimilarPrompt {

    private static let pronouns: Set = ["it", "that", "this", "those", "these", "them", "that one", "this one"]

    /// Whether the words after "like" point at a title instead of naming one. A
    /// capital names one: the films "It" and "Them!".
    static func isPronoun(_ title: String) -> Bool {
        guard title == title.lowercased() else {
            return false
        }
        let words = SearchPlanLexicon.normalize(title).split(separator: " ").map(String.init)
        guard let first = words.first, words.count == 2, ["that", "this"].contains(first) else {
            return pronouns.contains(words.joined(separator: " "))
        }
        return ["one", "movie", "film", "show", "series"].contains(words[1])
    }

    private static let subjects: Set = ["i", "i've", "ive", "we", "we've"]

    private static let adverbs: Set = ["have", "just", "really", "absolutely", "also", "recently", "finally"]

    /// Verbs that need no "I" in front: "Loved Arrival, any movies like it?".
    private static let pastVerbs: Set = ["loved", "liked", "enjoyed", "adored", "watched", "seen", "finished"]

    private static let verbs = pastVerbs.union(["love", "like", "enjoy", "adore", "saw"])

    /// What follows an "and" that starts a request: "I loved Dune and want more
    /// movies like it".
    private static let requestStarts: Set = [
        "i", "i'd", "i'm", "want", "need", "would", "am", "looking", "any", "what", "show", "give", "find", "now"
    ]

    /// Reads the title in "I loved Arrival, any movies like", and the request after it.
    private static func titleNamed(before lead: String) -> (title: String, request: String)? {
        let words = lead.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let end = endOfStatement(words) else {
            return nil
        }

        let statement = words[..<end]
        let withoutSubject = statement.drop { subjects.contains(SearchPlanLexicon.normalize($0)) }
        let withoutAdverbs = withoutSubject.drop { adverbs.contains(SearchPlanLexicon.normalize($0)) }
        guard let verb = withoutAdverbs.first.map(SearchPlanLexicon.normalize),
              (withoutSubject.count < statement.count ? verbs : pastVerbs).contains(verb)
        else {
            return nil
        }

        let title = TitleExtractor.title(
            from: withoutAdverbs.dropFirst().joined(separator: " "),
            strippingLeads: []
        ).trimmingCharacters(in: CharacterSet(charactersIn: " –—-:;"))
        guard !title.isEmpty, !isPronoun(title) else {
            return nil
        }
        return (title, words[end...].joined(separator: " "))
    }

    /// Where the sentence that names the title ends. A comma can be part of the
    /// title ("Crouching Tiger, Hidden Dragon"), so the end of a sentence counts
    /// first, and the last comma before the first.
    private static func endOfStatement(_ words: [String]) -> Int? {
        func end(_ marks: Set<Character>) -> Int? {
            words.lastIndex { $0.last.map(marks.contains) ?? false }.map { $0 + 1 }
        }
        return end([".", "!", "?", ";"]) ?? end([",", "–", "—", "-", ":"]) ?? words.indices.last { index in
            ["and", "so"].contains(words[index]) && index + 1 < words.count
                && requestStarts.contains(SearchPlanLexicon.normalize(words[index + 1]))
        }
    }

}

// MARK: - Titles that start with "Something Like"

extension SimilarPrompt {

    /// Whether a prompt is written like the film "Something Like Summer". The
    /// capital in "Like" separates it from "something like The Matrix".
    static func isSomethingLikeTitle(_ prompt: String) -> Bool {
        let words = prompt.split(whereSeparator: \.isWhitespace)
        guard words.count > 2, words[0] == "Something", words[1] == "Like" else {
            return false
        }
        return splittingQualification(prompt).qualification.isEmpty
            && !words.indices.dropFirst(3).contains { index in
                TrailingSlotClause.begins(SearchPlanLexicon.normalize(words[index...].joined(separator: " ")))
            }
    }

    /// The title left when a title that starts with "Something Like" turns out not
    /// to be one: "The Matrix" in "Something Like The Matrix".
    static func titleAfterSomethingLike(_ title: String) -> String? {
        let words = title.split(whereSeparator: \.isWhitespace)
        guard words.count > 2, words[0] == "Something", words[1] == "Like" else {
            return nil
        }
        return words.dropFirst(2).joined(separator: " ")
    }

}
