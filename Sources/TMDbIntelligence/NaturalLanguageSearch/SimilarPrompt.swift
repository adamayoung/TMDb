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

    /// The kind `title` is, when the prompt says so, as in "the show Fargo".
    let titleMediaType: SearchPlan.MediaType?

    /// The words that can hold a date, rating or list word for the results, normalized.
    let context: String

    /// Whether a list word is denied, or left over in the title: "less popular movies
    /// like Heat", "movies like Heat in cinemas near me".
    let hasUnreadListWord: Bool

    /// Reads a prompt, or returns `nil` when it names no title, as in "more movies
    /// like that one".
    init?(_ prompt: String) {
        // Leads are written with single spaces.
        let prompt = prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // "Die Hard but more like a comedy" is about the title before the remark.
        let isRemark = SearchPlanLexicon.contains(SearchPlanLexicon.normalize(prompt), "but more like")
        let leads = SearchPlanLexicon.similarLeads.filter { !isRemark || $0 != "more like" }
        let (lead, rest) = TitleExtractor.splitting(prompt, afterLeads: leads)
        let (described, qualification) = Self.splittingQualification(rest)
        let extraction = TitleExtractor.extract(from: described, strippingLeads: [])
        let (named, listClause) = Self.splittingListClause(extraction.title)

        var request = lead
        var title = named
        var titleMediaType = Self.mediaType(of: extraction)
        if Self.isPronoun(title) {
            guard let earlier = Self.titleNamed(before: lead) else {
                return nil
            }
            title = earlier.title
            titleMediaType = earlier.mediaType
            request = earlier.request
        }
        guard !title.isEmpty else {
            return nil
        }

        self.title = title
        self.titleMediaType = titleMediaType
        self.mediaType = Self.mediaType(in: request) ?? titleMediaType
        self.hasUnreadListWord = Self.hasListPhrase(inside: title)
            || Self.deniesList([request, listClause, qualification].joined(separator: " "))
        // "but from the 90s" and "but popular" are filters. Any other "but" only describes.
        let isFilter = TrailingSlotClause.begins(SearchPlanLexicon.normalize(qualification))
            || Self.beginsWithListPhrase(qualification)
        self.context = SearchPlanLexicon.normalize(
            [request, listClause, extraction.context, isFilter ? qualification : ""].joined(separator: " ")
        )
    }

    var plan: SearchPlan {
        var plan = SearchPlan(
            intent: .similar,
            mediaType: mediaType,
            title: title,
            date: RelativeDateParser.parse(context),
            minRating: RuntimeRatingParser.minRating(context),
            list: SearchPlanLexicon.listKind(in: context)
        )
        plan.titleMediaType = titleMediaType
        return plan
    }

    private static func mediaType(of extraction: TitleExtractor.Extraction) -> SearchPlan.MediaType? {
        extraction.isMarkedAsMovie ? .movie : mediaType(in: extraction.context)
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
            // "Popular but scarier" compares no title, and "Popular Mechanics but funnier" does.
            && (SearchPlanLexicon.listKind(in: text) == nil || ListRequest.mayBeTitle(title))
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

// MARK: - List words after the title

extension SimilarPrompt {

    /// Phrases that say so by themselves when they follow a title: "movies like Dune in
    /// cinemas". The others need "that are", as in "movies like Dune that are popular".
    private static let closingListPhrases = [
        "coming soon", "now playing", "out now", "in cinemas", "in theaters", "in theatres",
        "airing today", "on tv today", "on air today"
    ]

    private static let relativeLeads = ["that are", "which are", "that is", "which is", "that's"]

    private static let denials: Set = ["not", "aren't", "isn't", "never", "longer", "less", "least"]

    private static let listAdverbs: Set = [
        "currently", "really", "very", "quite", "pretty", "also", "still", "now", "both", "more"
    ]

    /// Splits off the words after a title that ask for a list: "that are popular", "in
    /// cinemas". Capitals make a phrase with no "that are" part of the title.
    private static func splittingListClause(_ text: String) -> (title: String, clause: String) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let split = words.indices.dropFirst().first { index in
            let isAdverb = ["currently", "still"].contains(words[index])
            let clause = words[(isAdverb ? index + 1 : index)...].joined(separator: " ")
            let normalized = SearchPlanLexicon.normalize(clause)
            if let lead = relativeLeads.first(where: { normalized.hasPrefix($0 + " ") }) {
                return beginsWithListPhrase(String(normalized.dropFirst(lead.count)))
            }
            // "Dune that aren't in cinemas" and "Dune not in cinemas" are not read.
            guard !words[1 ..< index].contains(where: ["that", "which"].contains),
                  words[index - 1] != "now", !denials.contains(words[index - 1])
            else {
                return false
            }
            return closingListPhrases.contains { phrase in
                clause.hasPrefix(phrase) && normalized.hasPrefix(phrase)
                    && normalized.dropFirst(phrase.count).split(separator: " ")
                    .allSatisfy { ListRequest.isRequestWord(String($0)) }
            }
        }
        guard let split else {
            return (text, "")
        }
        return (words[..<split].joined(separator: " "), words[split...].joined(separator: " "))
    }

    private static func beginsWithListPhrase(_ text: String) -> Bool {
        let words = SearchPlanLexicon.normalize(text).split(separator: " ").map(String.init)
        // "Now" is an adverb in "now in cinemas", and not in "now playing".
        let adverbCount = words.prefix(while: listAdverbs.contains).count
        return (0 ... adverbCount).contains { count in
            SearchPlanLexicon.listPhrases.contains { words.dropFirst(count).starts(with: $0) }
        }
    }

    /// Whether a list word is one the results must not have: "not in cinemas", "less
    /// popular".
    static func deniesList(_ text: String) -> Bool {
        let words = SearchPlanLexicon.normalize(text).split(separator: " ").map(String.init)
        return words.indices.contains { index in
            denials.contains(words[index]) && beginsWithListPhrase(words[(index + 1)...].joined(separator: " "))
        }
    }

    /// Whether a title has a list phrase in small letters after its first word. A title
    /// can begin with one: "popular mechanics for kids".
    private static func hasListPhrase(inside title: String) -> Bool {
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        return words.indices.dropFirst().contains { index in
            let rest = words[index...].joined(separator: " ")
            return words[index] == words[index].lowercased() && SearchPlanLexicon.listPhrases.contains { phrase in
                SearchPlanLexicon.normalize(rest).split(separator: " ").map(String.init).starts(with: phrase)
            }
        }
    }

}

// MARK: - A title named earlier

extension SimilarPrompt {

    private static let pronouns: Set = [
        "it", "that", "this", "those", "these", "them", "that one", "this one", "that movie", "this movie",
        "that film", "this film", "that show", "this show", "that series", "this series"
    ]

    /// What can follow a pointer: "any movies like it out there", "like it on Netflix".
    private static let pointerEnds: Set = ["out", "on", "that", "with", "which", "available"]

    /// Whether the words after "like" point at a title instead of naming one. A
    /// capital names one: the films "It" and "Them!".
    static func isPronoun(_ title: String) -> Bool {
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        return [2, 1].contains { length in
            guard words.count >= length else {
                return false
            }
            let pointer = words.prefix(length).joined(separator: " ")
            let next = words.dropFirst(length).first.map(SearchPlanLexicon.normalize)
            return pointer == pointer.lowercased()
                && pronouns.contains(SearchPlanLexicon.normalize(pointer))
                && (next.map(pointerEnds.contains) ?? true)
        }
    }

    private static let subjects: Set = ["i", "i've", "ive", "we", "we've"]

    private static let adverbs: Set = ["have", "just", "really", "absolutely", "also", "recently", "finally"]

    /// Verbs that need no "I" in front: "Loved Arrival, any movies like it?".
    private static let pastVerbs: Set = ["loved", "liked", "enjoyed", "adored", "watched", "seen", "finished"]

    private static let verbs = pastVerbs.union(["love", "like", "enjoy", "adore", "saw"])

    /// What comes between "I loved" and the title: "I finished watching Dark".
    private static let watchingWords: Set = ["watching", "rewatching", "seeing"]

    /// Remarks after the title: "I watched Arrival last night".
    private static let remarks = [
        "so much", "a lot", "last night", "last week", "last weekend", "yesterday", "tonight", "today", "recently",
        "again"
    ]

    /// What follows an "and" that starts a request: "I loved Dune and want more
    /// movies like it".
    private static let requestStarts: Set = [
        "i", "i'd", "i'm", "want", "need", "would", "am", "looking", "any", "what", "show", "give", "find", "now"
    ]

    /// Reads the title in "I loved Arrival, any movies like", and the request after it.
    private static func titleNamed(
        before lead: String
    ) -> (title: String, mediaType: SearchPlan.MediaType?, request: String)? {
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

        let named = withoutAdverbs.dropFirst().drop(while: watchingWords.contains).joined(separator: " ")
        let extraction = TitleExtractor.extract(
            from: droppingRemark(splittingQualification(named).title),
            strippingLeads: []
        )
        // "I saw Dune in theaters" says where, and does not ask for that.
        let title = splittingListClause(extraction.title).title
            .trimmingCharacters(in: CharacterSet(charactersIn: " –—-:;"))
        guard !title.isEmpty, !isPronoun(title) else {
            return nil
        }
        return (title, mediaType(of: extraction), words[end...].joined(separator: " "))
    }

    private static func droppingRemark(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?;:–—-"))
        guard let remark = remarks.first(where: { trimmed.hasSuffix(" " + $0) }) else {
            return title
        }
        return String(trimmed.dropLast(remark.count + 1))
    }

    /// Where the statement that names the title ends: at the last punctuation or
    /// "and" before the request. Earlier ones can belong to the title, as in "Dr.
    /// Strangelove" and "Crouching Tiger, Hidden Dragon".
    private static func endOfStatement(_ words: [String]) -> Int? {
        words.indices.last { index in
            guard index + 1 < words.count else {
                return false
            }
            return words[index].last.map { ".!?;,:–—-".contains($0) } == true
                || ["and", "so"].contains(words[index])
                && requestStarts.contains(SearchPlanLexicon.normalize(words[index + 1]))
        }.map { index in
            // An "and" belongs to the request, and punctuation to the statement.
            ["and", "so"].contains(words[index]) ? index : index + 1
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

    /// The prompt a title is after all, when it starts with "Something Like" and is
    /// not one: "Something Like The Matrix".
    static func fromSomethingLike(_ title: String) -> SimilarPrompt? {
        title.hasPrefix("Something Like ") ? SimilarPrompt(title) : nil
    }

}
