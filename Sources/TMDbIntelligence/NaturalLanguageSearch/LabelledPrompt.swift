//
//  LabelledPrompt.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// The words of a prompt, each with what it says. See ``TitleRequest``.
struct LabelledPrompt {

    enum Label: Equatable {

        /// "movies", which says that titles are asked for.
        case head

        /// A phrase that a name follows.
        case lead(TitleRequest.Relation)

        /// A phrase that a name comes before.
        case closing(TitleRequest.Relation)

        case genre([String])
        case mood(String)
        case origin(SearchPlanLexicon.Origin)

        /// "popular", "highly rated", "or later": a phrase that filters.
        case phrase

        /// "best" or "new".
        case quality

        /// Part of a date, runtime or rating.
        case filter

        /// A word that only asks for titles: "show me the".
        case request

        case name

    }

    struct Word {

        /// Normalized.
        let text: String

        /// The word of the prompt it is from. "Sci-Fi" is one word and two of these.
        let position: Int

        let isCapitalized: Bool

        /// Nil when nothing is known about the word, which makes it part of a name.
        var label: Label?

    }

    /// What says that titles are asked for.
    enum Head {
        case mediaWord
        case genre

        /// "What has Tom Hanks been in", "new releases with Tom Hanks".
        case implied
    }

    let prompt: [String]
    let asksForSeries: Bool

    /// Whether movies and shows are asked for alike, which no search of TMDb's answers.
    let asksForBothKinds: Bool
    private(set) var words: [Word]

    /// Labels some words of a prompt, or returns `nil` when one of them has a meaning that
    /// no label stands for.
    ///
    /// - Parameters:
    ///   - prompt: The words, as typed.
    ///   - titleStart: Where a "like X" was taken out, which "movies" must be in front of.
    init?(_ prompt: [String], titleStart: Int?) {
        let words = Self.words(in: prompt)
        let text = words.map(\.text).joined(separator: " ")
        let asksForSeries = SearchPlanLexicon.asksForTVSeries(text)
            || SearchPlanLexicon.contains(text, anyOf: ["sitcom", "sitcoms", "airing today"])
        let asksForMovies = SearchPlanLexicon.contains(text, anyOf: ["movie", "movies", "film", "films"])
        guard !SearchPlanLexicon.contains(text, anyOf: Self.wars)
        else {
            return nil
        }
        self.prompt = prompt
        self.asksForSeries = asksForSeries && !asksForMovies
        self.asksForBothKinds = asksForSeries
            && SearchPlanLexicon.contains(text, anyOf: ["movies and", "films and", "and movies", "and films"])
        self.words = words
        label()
        if let titleStart {
            let before = self.words.prefix { $0.position < titleStart }
            guard before.contains(where: { $0.label == .head || $0.label?.isGenre == true }) else {
                return nil
            }
        }
    }

    private static func words(in prompt: [String]) -> [Word] {
        prompt.indices.flatMap { index in
            prompt[index].split { "-_/".contains($0) }.compactMap { part in
                let text = SearchPlanLexicon.normalize(String(part))
                // "iZombie" and "A24" are written like names too.
                return text.isEmpty ? nil : Word(
                    text: text, position: index, isCapitalized: part.contains(where: \.isUppercase)
                )
            }
        }
    }

    mutating func setLabel(_ label: Label?, in range: Range<Int>) {
        for index in range {
            words[index].label = label
        }
    }

}

// MARK: - Labels

extension LabelledPrompt {

    private mutating func label() {
        var index = 0
        while index < words.count {
            if let (label, length) = phraseLabel(at: index) {
                setLabel(label, in: index ..< index + length)
                index += length
            } else {
                words[index].label = wordLabel(at: index)
                index += 1
            }
        }
        // "New releases" asks for films by itself.
        if !words.contains(where: { $0.label == .head }),
           let index = words.indices.first(where: { texts(from: $0).starts(with: ["new", "releases"]) }) {
            words[index + 1].label = .head
        }
        clearGenresInNames()
    }

    /// Takes the label off a genre that a name begins with: "Adventure Time shows".
    private mutating func clearGenresInNames() {
        guard let head = words.last(where: { $0.label == .head }), !head.isCapitalized else {
            return
        }
        for index in words.indices.dropLast() where words[index].label?.isGenre == true && words[index].isCapitalized {
            let next = words[index + 1]
            if next.isCapitalized, next.label == nil || next.label == .request {
                words[index].label = nil
            }
        }
    }

    func texts(from index: Int) -> ArraySlice<String> {
        words.map(\.text)[index...]
    }

    /// The label of a phrase or word that has a meaning wherever it is.
    private func phraseLabel(at index: Int) -> (label: Label, length: Int)? {
        let rest = texts(from: index)
        if let phrase = Self.requestPhrases.first(where: { rest.starts(with: $0) }) {
            return (.request, phrase.count)
        }
        if let phrase = SearchPlanLexicon.understoodPhrases.first(where: { rest.starts(with: $0) }) {
            return (.phrase, phrase.count)
        }
        if let lead = PromptLead.names.first(where: { rest.starts(with: $0.words) }), isLead(lead, at: index) {
            return (.lead(lead.relation), lead.words.count)
        }
        if index > 0, words[index - 1].label == nil,
           let closing = PromptLead.closings.first(where: { rest.starts(with: $0.words) }) {
            return (.closing(closing.relation), closing.words.count)
        }
        if let origin = origin(at: index) {
            return origin
        }
        if let genre = GenreLexicon.promptGenres(at: rest, isTVSeries: asksForSeries) {
            return (.genre(genre.names), genre.length)
        }
        return MoodLexicon.term(at: rest).map { (.mood($0.term), $0.length) }
    }

    /// Wars that a film can be about, which the genre does not say.
    private static let wars = [
        "world", "civil", "cold", "korean", "vietnam", "gulf", "iraq", "revolutionary"
    ].map { "\($0) war" }

    private static let requestPhrases = [["ever", "made"], ["looking", "for"], ["i'm"], ["please"]]

    /// Whether a name follows a phrase that can also begin a date, a rating or a
    /// country: "from the 90s", "with a rating over 8".
    private func isLead(_ lead: PromptLead, at index: Int) -> Bool {
        let next = index + lead.words.count
        guard next < words.count else {
            return false
        }
        if lead.words == ["of"] {
            return words[next].isCapitalized && !SearchPlanLexicon.isFilterWord(words[next].text)
        }
        guard lead.words == ["from"] else {
            return !RuntimeRatingParser.beginsWithRating(texts(from: index))
                && !(lead.words == ["with"] && isRatingPhrase(at: next))
        }
        return !SearchPlanLexicon.isFilterWord(words[next].text)
            && !["the", "this", "all", "around"].contains(words[next].text)
            && SearchPlanLexicon.country(texts(from: next)) == nil
    }

    private func isRatingPhrase(at index: Int) -> Bool {
        let start = SearchPlanLexicon.articles.contains(words[index].text) ? index + 1 : index
        return start < words.count && [["good", "ratings"], ["high", "rating"], ["high", "ratings"]].contains {
            texts(from: start).starts(with: $0)
        }
    }

    private func origin(at index: Int) -> (label: Label, length: Int)? {
        let rest = texts(from: index)
        // "New" is a word of the request, and "Zealand" is in the vocabulary.
        if rest.starts(with: ["new", "zealand"]) {
            return SearchPlanLexicon.origin("zealand").map { (.origin($0), 2) }
        }
        if index > 0, words[index - 1].text == "from", let country = SearchPlanLexicon.country(rest) {
            return (.origin(.country(country.code)), country.length)
        }
        return [3, 2, 1].lazy.filter { $0 <= rest.count }.compactMap { length in
            SearchPlanLexicon.origin(rest.prefix(length).joined(separator: " ")).map { (.origin($0), length) }
        }.first
    }

    private func wordLabel(at index: Int) -> Label? {
        let word = words[index].text
        if Self.headWords.contains(word), !isShowVerb(at: index) {
            return .head
        }
        if Self.qualityWords.contains(word) {
            return .quality
        }
        // "Star" is in "Star Wars" and "4 stars", and "long" in "Long Shot".
        if Self.unitWords.contains(word) {
            return isNearNumber(index) ? .filter : nil
        }
        if SearchPlanLexicon.isFilterWord(word) {
            return .filter
        }
        return ListRequest.isRequestWord(word) || Self.auxiliaries.contains(word) ? .request : nil
    }

    private func isShowVerb(at index: Int) -> Bool {
        words[index].text == "show" && index + 1 < words.count
            && SearchPlanLexicon.droppingShowVerb("show \(words[index + 1].text)") == words[index + 1].text
    }

    /// Whether a unit counts something, as in "4 stars" and "an hour and a half".
    private func isNearNumber(_ index: Int) -> Bool {
        if words[index].text == "half" {
            return texts(from: index).starts(with: ["half", "an", "hour"])
                || words[..<index].map(\.text).suffix(2) == ["and", "a"]
        }
        return [index - 2, index - 1, index + 1].contains {
            words.indices.contains($0) && Double(words[$0].text) != nil
        }
    }

    static let pluralHeads: Set = ["movies", "films", "shows", "series", "sitcoms", "filmography"]
    private static let headWords = pluralHeads.union(["movie", "film", "show", "sitcom"])
    static let bestWords: Set = ["best", "top", "greatest"]
    static let newWords: Set = ["new", "newest", "latest"]
    private static let qualityWords = bestWords.union(newWords)
    private static let unitWords: Set = [
        "star", "stars", "score", "scores", "long", "max", "half", "maximum", "minimum", "h"
    ]
    private static let auxiliaries: Set = ["has", "have", "had", "did", "does", "were"]

}

extension LabelledPrompt.Label {

    var isGenre: Bool {
        if case .genre = self {
            return true
        }
        return false
    }

    /// The relation a phrase in front of a name gives it.
    var leadRelation: TitleRequest.Relation? {
        if case .lead(let relation) = self {
            return relation
        }
        return nil
    }

    var closingRelation: TitleRequest.Relation? {
        if case .closing(let relation) = self {
            return relation
        }
        return nil
    }

    /// Whether a word with a capital can still be part of a name beside it: "Day" in
    /// "Doris Day", and not "Comedies".
    var canBeInName: Bool {
        self == .filter || self == .request
    }

}

// MARK: - What the words say

extension LabelledPrompt {

    var genres: [String] {
        words.reduce(into: []) { genres, word in
            if case .genre(let names) = word.label {
                genres += names.filter { !genres.contains($0) }
            }
        }
    }

    var moodTerm: String? {
        words.lazy.compactMap { word in
            if case .mood(let term) = word.label { term } else { nil }
        }.first
    }

    var origin: SearchPlanLexicon.Origin? {
        words.lazy.compactMap { word in
            if case .origin(let origin) = word.label { origin } else { nil }
        }.first
    }

    /// The words that can say when the titles are from, how long and how good they are.
    var filterText: String {
        let words = words.filter { word in
            switch word.label {
            case .head, .phrase, .quality, .filter, .request: true
            default: false
            }
        }
        return Self.namingCinemas(words.map(\.text).joined(separator: " "))
    }

    /// The same without "movies", for a sentence that has a "movies" of its own.
    var modifierText: String {
        words.filter { [.phrase, .quality, .filter, .request].contains($0.label) }.map(\.text).joined(separator: " ")
    }

    /// "At the cinema" is no list word, so the one it means is added.
    private static func namingCinemas(_ text: String) -> String {
        SearchPlanLexicon.contains(text, anyOf: cinemaPhrases) ? "\(text) in cinemas" : text
    }

    private static let cinemaPhrases = ["the", "at", "at the"].flatMap { lead in
        ["cinema", "cinemas", "theater", "theaters", "theatre", "theatres"].map { "\(lead) \($0)" }
    }

    /// What asks for titles, or nil when nothing does.
    ///
    /// A singular word is as often the end of a title, so without a name it counts only
    /// in small letters and after a word such as "a" or "good": "a scary movie", not
    /// "Scary Movie".
    func head(hasName: Bool) -> Head? {
        if let index = words.lastIndex(where: { $0.label == .head }) {
            guard words[index].text != "releases" else {
                return .implied
            }
            guard !isTitleEnd(index) else {
                return nil
            }
            let isPlural = Self.pluralHeads.contains(words[index].text)
            return isPlural || hasName || isSingularRequest(index) ? .mediaWord : nil
        }
        let genreWords = words.indices.filter { words[$0].label?.isGenre == true && !isTitleGenre($0) }
        let plurals = genreWords.filter { GenreLexicon.nouns.keys.contains(words[$0].text) }
        if let last = genreWords.last, plurals.count <= 1 {
            let isSingular = GenreLexicon.nouns.values.contains(words[last].text)
            if plurals.contains(last) || (isSingular && isSingularRequest(last)) {
                return .genre
            }
        }
        // "What was popular last year".
        if !hasName, words.contains(where: { $0.label == .phrase }), words.contains(where: { $0.label == .filter }) {
            return .implied
        }
        let isQuestion = words.contains { $0.label?.closingRelation != nil }
            && words.contains { Self.auxiliaries.contains($0.text) }
        let beginsWithLead = words.first?.label?.leadRelation.map { $0 != .maker && $0 != .any } == true
            && words.first?.text != "with" && words.first?.isCapitalized == false
        return hasName && (isQuestion || beginsWithLead) ? .implied : nil
    }

    /// Whether a genre is mostly in titles when it has a capital: "Unsolved Mysteries".
    private func isTitleGenre(_ index: Int) -> Bool {
        words[index].isCapitalized && ["mysteries", "romances"].contains(words[index].text)
    }

    /// Whether a title ends here: "Batman: The Animated Series", "The Rocky Horror
    /// Picture Show", "Top Cat: The Movie", "Bee Movie".
    private func isTitleEnd(_ index: Int) -> Bool {
        let word = words[index]
        // "A Series of Unfortunate Events".
        if prompt[word.position].hasSuffix(":") || texts(from: index).starts(with: ["series", "of"]) {
            return true
        }
        let before = words[..<index].lastIndex { $0.label?.isGenre != true && $0.text != "tv" }
        if let before, before > 0, words[before - 1].label == .name || words[before].label == .name,
           SearchPlanLexicon.articles.union(["and", "in"]).contains(words[before].text) {
            return true
        }
        if word.isCapitalized, ["movie", "film"].contains(word.text), index > 0,
           words[index - 1].label == .name, index == 1 || words[index - 2].label != .name {
            return true
        }
        let isSeriesTitle = word.text == "series" && words[..<index].contains { $0.text == "the" && $0.isCapitalized }
        return word.isCapitalized && (word.text == "show" || isSeriesTitle)
    }

    private func isSingularRequest(_ index: Int) -> Bool {
        index > 0 && !words[index].isCapitalized && words[index - 1].text != "in" && words[..<index].contains { word in
            [.phrase, .quality, .filter, .request].contains(word.label)
                && !["the", "of", "in", "and", "at", "on"].contains(word.text)
        }
    }

}
