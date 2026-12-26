//
//  GenreRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A prompt that names a genre or mood, such as "horror movies from the 80s" or "Tom
/// Hanks comedies".
///
/// It is read only when every word in front of a name or title is understood, because
/// titles have genre words in them too ("American Horror Story") and a language model
/// reads the rest better ("horror movies in space").
///
struct GenreRequest: Equatable {

    /// Whose titles, or titles like which, the genre narrows.
    enum Subject: Equatable {

        /// Every title of the genre, or those of a nationality.
        case titles(SearchPlanLexicon.Origin?)

        /// A name in front of the genre: "Tom Hanks comedies".
        case name(String)

        /// A phrase that a person's name follows, as a prompt without the genre:
        /// "movies with Adam Sandler".
        case person(String)

        /// A title to find others like, as a prompt without the genre: "movies like
        /// Superbad".
        case similar(String)

    }

    let subject: Subject

    /// TMDb's English names for the genres.
    let genres: [String]

    let moodTerm: String?

    /// The normalized prompt without its genre and mood, which the date, runtime,
    /// rating and list word are read from: "movies from the 80s".
    let filters: String

    /// The normalized words that ask for or filter the titles, without the genre and
    /// anything that is a name or title.
    let modifiers: String

    /// Whether the prompt says "movies" or "shows". "Comedies like Friends" does not.
    let namesMediaType: Bool

    /// Whether a name in it is certainly one. "time travel comedies" is written like
    /// "tom hanks comedies".
    let isNameCertain: Bool

    /// Reads a prompt, or returns `nil` when it names no genre or mood, is written
    /// like a title, or has a word that is not understood.
    init?(_ prompt: String) {
        let words = prompt.split(whereSeparator: \.isWhitespace).map(String.init)
        let normalized = words.map(SearchPlanLexicon.normalize)
        // "with a rating above 8" has no name in it.
        let end = words.indices.first {
            Self.leads.contains(normalized[$0]) && !Self.beginsWithRating(normalized[$0...])
        } ?? words.endIndex
        let tokens = Token.tokens(in: words[..<end])
        guard let description = Self.description(in: tokens),
              let head = Self.head(of: tokens, description: description),
              !Self.isPartOfName(description, in: tokens, head: head.index)
        else {
            return nil
        }

        let name = Self.nameRange(in: tokens, before: description.first)
        let nameText = name.map { Self.name(in: tokens[$0], words: words) }
        let origin = nameText.flatMap(SearchPlanLexicon.origin)
        let isNewZealand = nameText?.lowercased() == "zealand"
        let filters = tokens.indices.filter { index in
            !description.indices.contains(index) && name?.contains(index) != true
                && !(isNewZealand && index + 1 == name?.lowerBound)
        }
        let modifiers = filters.filter { $0 != head.index }.map { tokens[$0] }
        guard modifiers.allSatisfy(\.isUnderstood) else {
            return nil
        }

        let modifierText = modifiers.map(\.text).joined(separator: " ")
        let rest = words[end...]
        guard let subject = rest.isEmpty
            ? Self.subject(name: nameText, origin: origin)
            : Self.subject(following: rest, modifiers: modifierText, mediaWord: head.mediaWord),
            rest.isEmpty || nameText == nil
        else {
            return nil
        }

        self.subject = subject.subject
        self.isNameCertain = subject.isNameCertain
        self.genres = description.genres
        self.moodTerm = description.moodTerm
        self.namesMediaType = head.index != nil
        self.modifiers = "\(modifierText) \(Self.closingFilter(in: rest))"
        self.filters = SearchPlanLexicon.normalize(
            filters.map { $0 == head.index ? head.mediaWord : tokens[$0].text }.joined(separator: " ")
                + (head.index == nil ? " \(head.mediaWord)" : "") + " \(rest.joined(separator: " "))"
                + (SearchPlanLexicon.contains(modifierText, anyOf: Self.cinemaPhrases) ? " in cinemas" : "")
        )
    }

    /// The subject of a prompt that ends with the genre: "horror movies", "Tom Hanks
    /// comedies". One word in front is more likely a description ("dark comedies").
    private static func subject(
        name: String?,
        origin: SearchPlanLexicon.Origin?
    ) -> (subject: Subject, isNameCertain: Bool)? {
        guard let name, origin == nil else {
            return (.titles(origin), true)
        }
        guard name.contains(" ") else {
            return nil
        }
        let words = name.split(separator: " ").map(String.init)
        let isCapitalized = words.allSatisfy { $0.first?.isUppercase == true || $0 == "and" || $0 == "&" }
        // "Classic British" is written like "Dawn French".
        let endsWithNationality = words.last.flatMap(SearchPlanLexicon.origin) != nil
        return (.name(name), isCapitalized && !endsWithNationality)
    }

    /// The subject that follows the genre: "with Adam Sandler", "like Superbad".
    private static func subject(
        following words: ArraySlice<String>,
        modifiers: String,
        mediaWord: String
    ) -> (subject: Subject, isNameCertain: Bool)? {
        let phrase = words.joined(separator: " ")
        guard let lead = words.first.map(SearchPlanLexicon.normalize), similarLeads.contains(lead) else {
            return personLead(words, mediaWord: mediaWord).map { (.person($0.prompt), $0.isNameCertain) }
        }
        // A curated list has nothing to do with a title, and "top rated" is a rating too.
        guard [nil, .topRated].contains(SearchPlanLexicon.listKind(in: modifiers)) else {
            return nil
        }
        return (.similar("\(modifiers) \(mediaWord) \(phrase)"), true)
    }

}

extension GenreRequest {

    /// Whether the prompt has "by X", which a studio can be as well as a person.
    var isByMaker: Bool {
        guard case .person(let phrase) = subject else {
            return false
        }
        return SearchPlanLexicon.normalize(phrase).split(separator: " ").dropFirst().first == "by"
    }

    /// Whether the prompt says that the name in it is a person's: "comedies with X".
    var saysNameIsPersons: Bool {
        if case .person = subject {
            return true
        }
        return false
    }

}

// MARK: - Words

extension GenreRequest {

    /// A normalized word of the prompt, and what it says.
    private struct Token {

        let text: String

        /// The word of the prompt it is from. "Sci-Fi" is one word and two tokens.
        let word: Int

        let isCapitalized: Bool

        /// Whether it is one of the words that ask for titles or filter them.
        var isUnderstood = false

        static func tokens(in words: ArraySlice<String>) -> [Token] {
            let tokens = words.indices.flatMap { index in
                words[index].split { "-_/".contains($0) }.compactMap { part -> Token? in
                    let text = SearchPlanLexicon.normalize(String(part))
                    let first = part.first { $0.isLetter || $0.isNumber }
                    return text.isEmpty ? nil : Token(
                        text: text,
                        word: index,
                        isCapitalized: first?.isUppercase == true
                    )
                }
            }
            return understanding(tokens)
        }

        private static func understanding(_ tokens: [Token]) -> [Token] {
            var tokens = tokens
            for index in tokens.indices {
                let text = tokens[index].text
                tokens[index].isUnderstood = tokens[index].isUnderstood || ListRequest.isRequestWord(text)
                    || SearchPlanLexicon.isFilterWord(text)
                for phrase in SearchPlanLexicon.understoodPhrases
                    where tokens[index...].map(\.text).starts(with: phrase) {
                    for position in index ..< index + phrase.count {
                        tokens[position].isUnderstood = true
                    }
                }
            }
            return tokens
        }

    }

    /// Words that end the request, and that a name or title follows.
    private static let leads = similarLeads.union([
        "with", "starring", "featuring", "by", "directed", "written", "scored", "composed"
    ])

    static let similarLeads: Set = ["like", "similar"]

}

// MARK: - The genre

extension GenreRequest {

    /// The genres and mood a prompt names, and where.
    private struct Description {

        var genres: [String] = []
        var moodTerm: String?
        var indices: Set<Int> = []

        var first: Int {
            indices.min() ?? 0
        }

    }

    private static func description(in tokens: [Token]) -> Description? {
        let texts = tokens.map(\.text)
        let isTVSeries = SearchPlanLexicon.asksForTVSeries(texts.joined(separator: " "))
        var description = Description()
        var index = 0
        while index < texts.count {
            if let genre = GenreLexicon.promptGenres(at: texts[index...], isTVSeries: isTVSeries) {
                description.genres += genre.names.filter { !description.genres.contains($0) }
                description.indices.formUnion(index ..< index + genre.length)
                index += genre.length
            } else if let mood = MoodLexicon.term(at: texts[index...]) {
                guard description.moodTerm == nil else {
                    return nil
                }
                description.moodTerm = mood.term
                description.indices.formUnion(index ..< index + mood.length)
                index += mood.length
            } else {
                index += 1
            }
        }
        return description.indices.isEmpty ? nil : description
    }

    /// The word that says that titles are asked for, which is "movies", "shows" or
    /// the genre itself in "comedies".
    ///
    /// A singular one is as often the end of a title, so it counts only without a
    /// capital and after a word such as "a" or "good": "a scary movie", not "Scary
    /// Movie". The index is `nil` when the genre is the word.
    private static func head(of tokens: [Token], description: Description) -> (index: Int?, mediaWord: String)? {
        let text = tokens.map(\.text).joined(separator: " ")
        let asksForSeries = SearchPlanLexicon.asksForTVSeries(text)
        let asksForMovies = SearchPlanLexicon.contains(text, anyOf: ["movie", "movies", "film", "films"])
        guard !(asksForSeries && asksForMovies) else {
            return nil
        }
        let mediaWord = asksForSeries ? "shows" : "movies"

        let isShowVerb = { (index: Int) in
            tokens[index].text == "show" && index + 1 < tokens.count
                && SearchPlanLexicon.droppingShowVerb("show \(tokens[index + 1].text)") == tokens[index + 1].text
        }
        if let index = tokens.indices.last(where: { mediaWords.contains(tokens[$0].text) && !isShowVerb($0) }) {
            let isPlural = tokens[index].text.hasSuffix("s")
            return isPlural || isSingularRequest(tokens, noun: index, description: description)
                ? (index, mediaWord) : nil
        }

        let plurals = description.indices.filter { GenreLexicon.nouns.keys.contains(tokens[$0].text) }
        let singulars = description.indices.filter { GenreLexicon.nouns.values.contains(tokens[$0].text) }
        guard plurals.count <= 1, let last = plurals.union(singulars).max() else {
            return nil
        }
        return plurals.contains(last) || (plurals.isEmpty && isSingularRequest(
            tokens,
            noun: last,
            description: description
        ))
            ? (nil, mediaWord) : nil
    }

    /// Whether a genre word belongs to a name: that of a war, or a title in front of
    /// "series" as in "Adventure Time series".
    private static func isPartOfName(_ description: Description, in tokens: [Token], head: Int?) -> Bool {
        let isWar = description.indices.contains { index in
            tokens[index].text == "war" && index > 0 && warNames.contains(tokens[index - 1].text)
        }
        guard !isWar, let head, let last = description.indices.max(), last + 1 < head else {
            return isWar
        }
        let next = tokens[last + 1]
        return next.isCapitalized && !tokens[head].isCapitalized && !SearchPlanLexicon.isFilterWord(next.text)
    }

    /// Words in front of "war" that make it a certain one.
    private static let warNames: Set = [
        "world", "civil", "cold", "korean", "vietnam", "gulf", "iraq", "revolutionary"
    ]

    private static let mediaWords: Set = ["movie", "movies", "film", "films", "show", "shows", "series"]

    private static func isSingularRequest(_ tokens: [Token], noun: Int, description: Description) -> Bool {
        !tokens[noun].isCapitalized && tokens[..<min(noun, description.first)].contains {
            $0.isUnderstood && !["the", "of", "in", "and", "at", "on"].contains($0.text)
        }
    }

}

// MARK: - Names

extension GenreRequest {

    /// Where the words in front of the genre that are not understood are, when all
    /// that is between them could belong to a name.
    private static func nameRange(in tokens: [Token], before genre: Int) -> Range<Int>? {
        guard let start = tokens[..<genre].firstIndex(where: { !$0.isUnderstood }) else {
            return nil
        }
        // "Day" is part of the name in "Doris Day comedies", and "90s" is not in "Tom
        // Hanks 90s comedies".
        let end = tokens[start ..< genre].lastIndex { !$0.isUnderstood || $0.isCapitalized } ?? start
        let isName = tokens[start ... end].allSatisfy {
            !$0.isUnderstood || $0.isCapitalized || ["and", "&"].contains($0.text)
        }
        return isName ? start ..< end + 1 : nil
    }

    private static func name(in tokens: ArraySlice<Token>, words: [String]) -> String {
        guard let first = tokens.first?.word, let last = tokens.last?.word else {
            return ""
        }
        // A comma between two names stays.
        let name = words[first ... last].joined(separator: " ")
            .trimmingCharacters(in: SearchPlanLexicon.edgePunctuation)
            .replacingOccurrences(of: "’", with: "'")
        return name.hasSuffix("'s") ? String(name.dropLast(2)) : name
    }

    /// The phrase a name follows, and whether the phrase or the name's capital says
    /// that it is one: "with" is followed by other things too.
    private static func personLead(
        _ words: ArraySlice<String>,
        mediaWord: String
    ) -> (prompt: String, isNameCertain: Bool)? {
        let lead = words.first.map(SearchPlanLexicon.normalize) ?? ""
        let phrase = words.joined(separator: " ")
        guard lead == "with" || lead == "by" else {
            return (phrase, true)
        }
        guard let next = words.dropFirst().first, next.first?.isLetter == true,
              !SearchPlanLexicon.articles.contains(next.lowercased())
        else {
            return nil
        }
        return ("\(mediaWord) \(phrase)", lead == "by" || next.first?.isUppercase == true)
    }

}
