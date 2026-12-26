//
//  LabelledPrompt+Meaning.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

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

    /// Whether there are two nationalities or moods, of which a plan can have one.
    var hasSeveralOriginsOrMoods: Bool {
        let origins = words.map(\.label).filter { if case .origin = $0 { true } else { false } }
        let moods = words.map(\.label).filter { if case .mood = $0 { true } else { false } }
        return [origins, moods].contains { labels in labels.contains { $0 != labels.first } }
    }

    /// The words that are not in a name.
    var ownWords: String {
        words.filter { $0.label != .name }.map(\.text).joined(separator: " ")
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
