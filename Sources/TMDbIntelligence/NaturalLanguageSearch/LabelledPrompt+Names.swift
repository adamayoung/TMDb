//
//  LabelledPrompt+Names.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension LabelledPrompt {

    /// Joins the words that nothing is known about into names, and says how each is
    /// related to the titles.
    ///
    /// - Returns: The names, or `nil` when a word is neither in a name nor understood,
    ///   as "Netflix" in "movies on Netflix".
    mutating func takeNames() -> [TitleRequest.Name]? {
        var runs: [NameRun] = []
        while let start = words.firstIndex(where: { $0.label == nil }) {
            guard let run = NameRun(at: start, in: self) else {
                return nil
            }
            setLabel(.name, in: run.range)
            runs.append(run)
        }
        // A dash by itself is in a title.
        guard hasNameAfterEveryLead, !runs.contains(where: { $0.text.contains(" - ") }) else {
            return nil
        }
        let description = Description(
            hasGenre: words.contains { $0.label?.isGenre == true } || moodTerm != nil,
            hasList: words.contains { $0.label == .phrase },
            hasOther: origin != nil || words.contains { $0.label == .filter && SearchPlanLexicon.isDateWord($0.text) },
            nameCount: runs.count
        )
        guard runs.allSatisfy({ $0.mayBeName(beside: description) }) else {
            return nil
        }
        return runs.flatMap { run in
            run.relations.map {
                TitleRequest.Name(
                    text: run.text, relation: $0, longText: run.longText,
                    isCertain: run.isCertain(beside: description)
                )
            }
        }
    }

    /// What a prompt has besides a name, which decides how sure it is that it is one.
    fileprivate struct Description {

        let hasGenre: Bool
        let hasList: Bool

        /// Whether it has a nationality or a date.
        let hasOther: Bool
        let nameCount: Int

    }

    /// Whether each phrase that a name follows has one, or another phrase that has, as
    /// in "starring and directed by Clint Eastwood".
    private var hasNameAfterEveryLead: Bool {
        words.indices.allSatisfy { index in
            guard words[index].label?.leadRelation != nil else {
                return true
            }
            let next = words[(index + 1)...].first { $0.label != .request }?.label
            return next == .name || next?.leadRelation != nil
        }
    }

}

/// Neighbouring words that make a name.
private struct NameRun {

    let range: Range<Int>
    let text: String
    let longText: String?

    /// What the phrases beside the name say. "Starring and directed by" says two things.
    let relations: [TitleRequest.Relation]

    private let words: [LabelledPrompt.Word]
    private let hasPhrase: Bool

    /// The phrase in front of the name, when that is what relates it.
    private let lead: String?

    init?(at start: Int, in labelled: LabelledPrompt) {
        let all = labelled.words
        let range = Self.range(around: start, in: labelled)
        let run = Array(all[range])
        guard !run.contains(where: { !$0.isCapitalized && Self.functionWords.contains($0.text) }) else {
            return nil
        }

        let before = all[..<range.lowerBound].lastIndex { $0.label != .request }
        let leads = before.map { Self.leads(endingAt: $0, in: all) } ?? []
        let closing = range.upperBound < all.count ? all[range.upperBound].label?.closingRelation : nil
        if leads.isEmpty, closing == nil, all[..<range.lowerBound].contains(where: { $0.label == .head }) {
            return nil
        }

        self.range = range
        self.words = run
        self.hasPhrase = !leads.isEmpty || closing != nil
        self.lead = leads.isEmpty ? nil : before.map { all[$0].text }
        self.relations = leads.isEmpty ? [closing ?? .any] : leads

        let text = Self.text(of: range, in: labelled)
        let longRange = hasPhrase ? range : Self.addingRequestWords(before: range, in: all)
        let longText = Self.text(of: longRange, in: labelled)
        // "Gun" is no name for "Top Gun".
        self.text = text.contains(" ") || longRange.count == range.count ? text : longText
        self.longText = self.text == longText ? nil : longText
    }

    // MARK: - What is in the name

    private static func range(around start: Int, in labelled: LabelledPrompt) -> Range<Int> {
        let words = labelled.words
        var range = start ..< start + 1
        while let length = lengthOfJoin(after: range, in: words) {
            range = range.lowerBound ..< range.upperBound + length
        }
        while range.lowerBound > 0, joins(range.lowerBound - 1, before: range, in: labelled) {
            range = range.lowerBound - 1 ..< range.upperBound
        }
        return range
    }

    /// How many of the words after a name go on with it, or nil when none do.
    private static func lengthOfJoin(after range: Range<Int>, in words: [LabelledPrompt.Word]) -> Int? {
        guard range.upperBound < words.count else {
            return nil
        }
        let next = words[range.upperBound]
        let isCapitalized = words[range.lowerBound].isCapitalized
        if next.label == nil || next.position == words[range.upperBound - 1].position {
            return 1
        }
        if next.isCapitalized, next.label?.canBeInName == true {
            return 1
        }
        // "Eve Best", "Dawn French" and "doris day".
        if range.count == 1, next.isCapitalized == isCapitalized {
            let isSurname = isCapitalized
                ? next.label == .quality || next.label?.isOrigin == true
                : surnames.contains(next.text) && next.label != .head
            if isSurname {
                return 1
            }
        }
        // "Lord of the Rings", "Tom Hanks and Meg Ryan".
        let small = words[range.upperBound...].prefix { smallWords.contains($0.text) && $0.label != .head }.count
        let end = range.upperBound + small
        guard small > 0, end < words.count, words[end].label == nil, words[end].isCapitalized == isCapitalized else {
            return nil
        }
        return small + 1
    }

    /// Whether the word in front of a name is part of it: "The" in "The Hobbit", "Under"
    /// in "Under Siege", "Adventure" in "Adventure Time shows".
    private static func joins(_ index: Int, before range: Range<Int>, in labelled: LabelledPrompt) -> Bool {
        let words = labelled.words
        let word = words[index]
        if word.position == words[range.lowerBound].position {
            return true
        }
        // "With French Stewart", and "with English subtitles", which is nobody.
        if word.label?.isOrigin == true, index > 0, words[index - 1].label?.leadRelation != nil {
            return true
        }
        guard word.isCapitalized, words[range.lowerBound].isCapitalized else {
            return !word.isCapitalized && word.text == "the" && range.count == 1 && index == 0
                && !words[range.lowerBound].isCapitalized
        }
        switch word.label {
        case .request:
            return word.position > 0 || word.text == "the"
        case .filter:
            return !SearchPlanLexicon.isDateWord(word.text) || ["before", "after"].contains(word.text)
        case .genre:
            return !words.contains { $0.label == .head && $0.isCapitalized } && words.contains { $0.label == .head }
        case .origin:
            return range.count == 1 && index == 0 && words.count == 3
                && !DescribedTitle.isNetwork([words[range.lowerBound].text])
        default:
            return false
        }
    }

    /// Adds the capitalised words that may ask for the titles or start one.
    private static func addingRequestWords(before range: Range<Int>, in words: [LabelledPrompt.Word]) -> Range<Int> {
        var start = range.lowerBound
        while start > 0, words[start - 1].isCapitalized, [.quality, .request].contains(words[start - 1].label) {
            start -= 1
        }
        return start ..< range.upperBound
    }

    private static func text(of range: Range<Int>, in labelled: LabelledPrompt) -> String {
        let positions = labelled.words[range].map(\.position)
        guard let first = positions.first, let last = positions.last else {
            return ""
        }
        // A comma between two names stays.
        let text = labelled.prompt[first ... last].joined(separator: " ")
            .trimmingCharacters(in: SearchPlanLexicon.edgePunctuation)
            .replacingOccurrences(of: "’", with: "'")
        return text.hasSuffix("'s") ? String(text.dropLast(2)) : text
    }

    private static func leads(endingAt index: Int, in words: [LabelledPrompt.Word]) -> [TitleRequest.Relation] {
        guard let relation = words[index].label?.leadRelation else {
            return []
        }
        let start = words[..<index].lastIndex { $0.label != words[index].label } ?? index
        let before = words[...start].lastIndex { $0.label != .request }
        let earlier = before.flatMap { $0 < index ? words[$0].label?.leadRelation : nil }
        return [earlier, relation].compactMap(\.self)
    }

    private static let smallWords: Set = ["of", "the", "in", "to", "a", "for", "at", "on", "and", "&"]

    /// Surnames that are words of a request too.
    private static let surnames: Set = ["day", "best", "long", "french", "english"]

    /// Words that no name has in small letters, and that say something this does not read.
    private static let functionWords: Set = [
        "about", "set", "based", "versus", "vs", "near", "where", "when", "while", "than", "using", "into", "my",
        "your", "his", "her", "their", "its", "if", "like", "similar", "because", "been", "but", "it", "he", "she",
        "they", "him", "creator", "creators", "director", "directors", "maker", "makers", "writer", "writers",
        "genre", "genres", "people", "actor", "actors", "actress", "actresses", "fans"
    ]

    // MARK: - Whether it is a name

    private var hasCapitals: Bool {
        words.contains(where: \.isCapitalized)
    }

    private var isOneWord: Bool {
        !text.contains(" ")
    }

    private var beginsWithArticle: Bool {
        words.first.map { SearchPlanLexicon.articles.contains($0.text) } ?? false
    }

    /// Whether the words can be a name at all. One word in small letters is mostly a
    /// description ("zombie movies"), and worth looking up only when the rest of the
    /// prompt can be answered without it.
    func mayBeName(beside description: LabelledPrompt.Description) -> Bool {
        guard !hasCapitals else {
            return true
        }
        if hasPhrase, lead != "with" {
            return true
        }
        guard isOneWord || (beginsWithArticle && hasPhrase) else {
            return true
        }
        return description.nameCount > 1 || (description.hasGenre && !beginsWithArticle)
            || (description.hasOther && !hasPhrase) || (description.hasList && hasPhrase && !beginsWithArticle)
    }

    func isCertain(beside description: LabelledPrompt.Description) -> Bool {
        if hasPhrase {
            return hasCapitals || lead == nil || (lead == "with" ? !description.hasGenre : lead != "from")
        }
        guard let first = words.first, first.isCapitalized,
              !words.contains(where: { SearchPlanLexicon.articles.contains($0.text) }),
              !SearchPlanLexicon.beginsWithDescription(SearchPlanLexicon.normalize(text))
        else {
            return false
        }
        guard description.hasGenre else {
            return true
        }
        let isAllCapitals = words.allSatisfy { $0.isCapitalized || ["and", "&"].contains($0.text) }
        let endsWithNationality = words.last.map { SearchPlanLexicon.origin($0.text) != nil } ?? false
        return isAllCapitals && !isOneWord && !endsWithNationality
    }

}

private extension LabelledPrompt.Label {

    var isOrigin: Bool {
        if case .origin = self {
            return true
        }
        return false
    }

}
