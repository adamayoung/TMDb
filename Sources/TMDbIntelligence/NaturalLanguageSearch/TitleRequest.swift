//
//  TitleRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A prompt that asks for movies or shows, as "best Korean thrillers with Song Kang-ho
/// from the 2010s" does.
///
/// Every word of it is a part with a meaning of its own: a genre, a nationality, a
/// date. The parts stand in any order, and what one says does not depend on the
/// others. Words that are none of these are names, and the phrase in front of a name
/// says how it is related to the titles.
///
struct TitleRequest {

    /// What a name has to do with the titles.
    enum Relation: Equatable {

        /// "X movies": a person, a studio, a title or a series of films.
        case any

        /// "movies by X", "movies from X": a person or a studio.
        case maker

        /// "movies with X".
        case cast

        /// "movies directed by X", with the job.
        case crew(String)

    }

    struct Name: Equatable {

        let text: String
        let relation: Relation

        /// The name with the capitalised words in front of it that may ask for the
        /// titles or start one: "Top Gun", "Best Tom Hanks".
        var longText: String?

        /// Whether the prompt is certainly written like a name there. "time travel
        /// movies" is written like "tom hanks movies".
        let isCertain: Bool

    }

    let names: [Name]

    /// The title in "movies like X".
    let similar: SimilarPrompt?

    /// TMDb's English names for the genres.
    let genres: [String]

    let moodTerm: String?
    let origin: SearchPlanLexicon.Origin?

    /// The normalized words that are no name, genre, mood or nationality, which the
    /// date, runtime, rating and list word are read from.
    let filters: String

    /// The words of the prompt without its names and the title in "like X".
    let ownWords: String

    let asksForSeries: Bool
    let asksForBothKinds: Bool

    /// Whether the prompt says "movies" or "shows". "Comedies like Friends" does not.
    let namesMediaType: Bool

    /// Reads a prompt, or returns `nil` when it does not ask for titles or has a word
    /// that is not understood.
    init?(_ prompt: String) {
        let prompt = SearchPlanLexicon.droppingCourtesy(prompt)
        let normalized = SearchPlanLexicon.normalize(prompt)
        guard SearchPlanLexicon.titleLeads(in: normalized).allSatisfy(SearchPlanLexicon.similarLeads.contains),
              !SearchPlanLexicon.isMovieTitle(prompt), !Self.rulesSomethingOut(normalized),
              !SearchPlanLexicon.contains(normalized, anyOf: ListRequest.audiencePhrases)
        else {
            return nil
        }
        var words = prompt.split(whereSeparator: \.isWhitespace).map(String.init)
        let clause = SimilarClause(in: words)
        if let clause {
            words.removeSubrange(clause.range)
        }
        guard var labelled = LabelledPrompt(words, titleStart: clause?.range.lowerBound),
              let names = labelled.takeNames(), let head = labelled.head(hasName: !names.isEmpty)
        else {
            return nil
        }

        var similar: SimilarPrompt?
        if let clause {
            guard let read = clause.prompt(after: labelled) else {
                return nil
            }
            similar = read
        }
        self.similar = similar
        self.names = names
        self.genres = labelled.genres
        self.moodTerm = labelled.moodTerm
        self.origin = labelled.origin
        self.asksForSeries = labelled.asksForSeries
        self.asksForBothKinds = labelled.asksForBothKinds
        self.namesMediaType = head == .mediaWord
        self.ownWords = labelled.ownWords + (clause == nil ? "" : " like")
        self.filters = [labelled.filterText, clause?.filterText(in: similar) ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " ")
        guard isUnderstood, !labelled.hasSeveralOriginsOrMoods else {
            return nil
        }
    }

    /// Whether the plan is certainly what the prompt asks for. Titles like another are
    /// worth more than what a name in front of them turns out to be, and movies are half
    /// of "horror movies and shows".
    var isCertain: Bool {
        similar != nil || (names.allSatisfy(\.isCertain) && !asksForBothKinds)
    }

    func name(_ text: String) -> Name? {
        names.first { $0.text == text }
    }

    private static let negations: Set = ["not", "never", "without", "except", "excluding", "or", "nor"]

    /// "Movies without Tom Hanks" and "horror or comedy movies" ask for what discover
    /// cannot be asked, and "or" in "2 hours or less" is part of a longer phrase.
    private static func rulesSomethingOut(_ normalized: String) -> Bool {
        let words = normalized.split(separator: " ").map(String.init)
        return words.indices.contains { index in
            (negations.contains(words[index]) || words[index].hasSuffix("n't"))
                && !SearchPlanLexicon.understoodPhrases.contains { words[index...].starts(with: $0) }
        }
    }

}

// MARK: - Like a title

/// "like Inception" and what follows it, up to a phrase that says who else is asked for.
private struct SimilarClause {

    let range: Range<Int>
    private let words: [String]

    /// Finds the clause, or returns `nil` when the words have none.
    init?(in words: [String]) {
        let normalized = words.map(SearchPlanLexicon.normalize)
        let start = words.indices.dropFirst().first { index in
            words[index] == "like"
                || (words[index] == "similar" && index + 1 < words.count && words[index + 1] == "to")
        }
        guard let start else {
            return nil
        }
        let title = start + (words[start] == "like" ? 1 : 2)
        let end = words.indices.first { index in
            index > title && Self.isPersonClause(at: index, in: words, normalized: normalized)
        }
        self.range = start ..< (end ?? words.count)
        self.words = Array(words[start ..< (end ?? words.count)])
    }

    /// Whether the words from here on are about a person and not in the title. Two
    /// capitals must follow "with" and "by", as in "with Tom Hanks", because one can be in
    /// the title: "Dances with Wolves", "Stand by Me". Two follow "from" in "Escape from New
    /// York", so that is always in it.
    private static func isPersonClause(at index: Int, in words: [String], normalized: [String]) -> Bool {
        guard words[index].first?.isLowercase == true,
              let lead = PromptLead.names.first(where: { normalized[index...].starts(with: $0.words) }),
              !["from", "of"].contains(lead.words[0])
        else {
            return false
        }
        let name = words[(index + lead.words.count)...].prefix(2)
        let capitals = name.prefix { $0.first?.isUppercase == true }.count
        return capitals >= ([["with"], ["by"]].contains(lead.words) ? 2 : 1)
    }

    /// Reads the title, with the words in front of it that can hold a list word.
    func prompt(after labelled: LabelledPrompt) -> SimilarPrompt? {
        let media = labelled.asksForBothKinds ? "movies and shows" : labelled.asksForSeries ? "shows" : "movies"
        let similar = SimilarPrompt("\(labelled.modifierText) \(media) \(words.joined(separator: " "))")
        return similar?.hasUnreadListWord == true ? nil : similar
    }

    /// The date, runtime and list word that follow the title.
    func filterText(in similar: SimilarPrompt?) -> String {
        let words = similar?.context.split(separator: " ").map(String.init) ?? []
        // "From 2000 to 2010" has a "to" as well.
        let isLead: (Int) -> Bool = { words[$0] == "like" || words[$0 ..< words.count].starts(with: ["similar", "to"]) }
        guard let start = words.indices.first(where: isLead) else {
            return ""
        }
        return words[(start + (words[start] == "like" ? 1 : 2))...].joined(separator: " ")
    }

}

/// A phrase that a name follows.
struct PromptLead {

    let words: [String]
    let relation: TitleRequest.Relation

    private init(_ phrase: String, _ relation: TitleRequest.Relation) {
        self.words = phrase.split(separator: " ").map(String.init)
        self.relation = relation
    }

    private static let composer = TitleRequest.Relation.crew("Original Music Composer")

    /// Longer phrases first, so that "with music by" is not "with" and a name.
    static let names = [
        PromptLead("written and directed by", .crew("Director")),
        PromptLead("directed and written by", .crew("Director")),
        PromptLead("with music by", composer), PromptLead("with a score by", composer),
        PromptLead("directed by", .crew("Director")), PromptLead("written by", .crew("Writer")),
        PromptLead("music by", composer), PromptLead("scored by", composer), PromptLead("composed by", composer),
        PromptLead("starring", .cast), PromptLead("featuring", .cast), PromptLead("with", .cast),
        PromptLead("made by", .maker), PromptLead("by", .maker), PromptLead("from", .maker), PromptLead("of", .any)
    ]

    /// Phrases that a name comes before: "films Bruce Willis has been in", "what has
    /// Christopher Nolan directed".
    static let closings = [
        PromptLead("has been in", .cast), PromptLead("have been in", .cast), PromptLead("been in", .cast),
        PromptLead("is in", .cast), PromptLead("was in", .cast), PromptLead("stars in", .cast),
        PromptLead("starred in", .cast), PromptLead("appears in", .cast), PromptLead("appeared in", .cast),
        PromptLead("acted in", .cast), PromptLead("directed", .crew("Director")), PromptLead("wrote", .crew("Writer")),
        PromptLead("written", .crew("Writer")), PromptLead("scored", composer), PromptLead("made", .maker)
    ]

}
