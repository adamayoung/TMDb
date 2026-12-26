//
//  CreditedPeople.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The people in a prompt that names more than one, each after a phrase that says what
/// they did: "movies with Tom Hanks directed by Steven Spielberg", "Steven Spielberg
/// movies with Tom Hanks".
///
/// Only prompts for movies are read, because TMDb cannot filter TV series by person.
///
struct CreditedPeople: Equatable {

    /// Those named without a job.
    let people: [String]

    /// Those named with one.
    let crew: [SearchPlan.CrewCredit]

    /// Whether every name is certainly one. "time travel movies directed by James
    /// Cameron" is written like "tom hanks movies directed by Steven Spielberg".
    let isNameCertain: Bool

    /// Reads a prompt, or returns `nil` when it does not name two people this way.
    init?(_ prompt: String) {
        let words = prompt.split(whereSeparator: \.isWhitespace).map(String.init)
        let clauses = Self.clauses(in: words)
        let normalized = SearchPlanLexicon.normalize(prompt)
        guard let first = clauses.first, SearchPlanLexicon.titleLeads(in: normalized).isEmpty,
              !SearchPlanLexicon.asksForTVSeries(normalized),
              let subject = Subject(words[..<first.start], isBeforeWith: first.lead.phrase == ["with"]),
              clauses.allSatisfy({ !$0.name.isEmpty }),
              clauses.count + (subject.name == nil ? 0 : 1) > 1
        else {
            return nil
        }
        self.people = [subject.name].compactMap(\.self) + clauses.filter { $0.lead.role == nil }.map(\.name)
        self.crew = clauses.compactMap(\.credit)
        self.isNameCertain = subject.isNameCertain
    }

    /// The words of the normalized prompt that are not a name.
    func words(around text: String) -> String {
        (people + crew.map(\.name)).reduce(" \(text) ") { words, name in
            words.replacingOccurrences(of: " \(SearchPlanLexicon.normalize(name)) ", with: " ")
        }
        .trimmingCharacters(in: .whitespaces)
    }

    /// Those a prompt of any shape names after a phrase for a job: "something with Tom
    /// Hanks in it, directed by Steven Spielberg".
    static func crew(in prompt: String) -> [SearchPlan.CrewCredit] {
        clauses(in: prompt.split(whereSeparator: \.isWhitespace).map(String.init))
            .filter { !$0.name.isEmpty }
            .compactMap(\.credit)
    }

}

extension SearchPlan {

    /// Moves the people a prompt names for a job from `people` to `crew`, when it names
    /// somebody else too. Neither name recognition nor the on-device model says which of
    /// two people has the job.
    mutating func separateCrew(namedIn prompt: String) {
        guard [.byPerson, .find, .browse, .mood].contains(intent), crew.isEmpty, mediaType != .tv,
              !SearchPlanLexicon.asksForTVSeries(SearchPlanLexicon.normalize(prompt))
        else {
            return
        }
        // The prompt's words can go on after the name: "directed by steven spielberg
        // about the war". Then the plan's own names are better.
        let credits = CreditedPeople.crew(in: prompt).flatMap { credit in
            let names = credit.isOnlyNames ? [] : people.filter { credit.contains($0) }
            return names.isEmpty ? [credit] : names.map(credit.named)
        }
        let others = people.filter { person in !credits.contains { $0.isFor(person) } }
        guard !credits.isEmpty, !others.isEmpty else {
            return
        }
        people = others
        crew = credits
        // "Produced by Brad Pitt and directed by Barry Jenkins" can leave Pitt his job.
        let department = SearchPlanExecutor.department(forCrewRole: crewRole)
        if credits.contains(where: { SearchPlanExecutor.department(forCrewRole: $0.role) == department }) {
            crewRole = nil
            isCrewRoleImplied = false
        }
    }

}

private extension SearchPlan.CrewCredit {

    /// Words that have no capital between the parts of a name, or between two names.
    static let nameJoiners: Set = ["and", "&", "da", "de", "del", "della", "der", "di", "la", "le", "van", "von"]

    /// Whether capitals say that no other words follow the name. Name recognition cuts
    /// and splits names, so its "Michael" must not replace "Michael B. Jordan".
    var isOnlyNames: Bool {
        name.split(separator: " ").allSatisfy { word in
            word.first?.isLowercase == false || Self.nameJoiners.contains(String(word))
        }
    }

    func contains(_ person: String) -> Bool {
        SearchPlanLexicon.contains(SearchPlanLexicon.normalize(name), SearchPlanLexicon.normalize(person))
    }

    /// Name recognition can also keep the words in front: "directed by Steven Spielberg".
    func isFor(_ person: String) -> Bool {
        contains(person)
            || " \(SearchPlanLexicon.normalize(person))".hasSuffix(" by \(SearchPlanLexicon.normalize(name))")
    }

    func named(_ name: String) -> Self {
        var credit = Self(name: name, role: role)
        credit.isRoleImplied = isRoleImplied
        return credit
    }

}

// MARK: - The words before the first phrase

extension CreditedPeople {

    /// What comes before the first phrase that a name follows: nothing, words that ask
    /// for movies, or a name and "movies".
    private struct Subject {

        var name: String?
        var isNameCertain = true

        init?(_ words: ArraySlice<String>, isBeforeWith: Bool) {
            let text = words.joined(separator: " ")
            let normalized = SearchPlanLexicon.trimmingTrailingSlots(SearchPlanLexicon.normalize(text))
            let parts = normalized.split(separator: " ").map(String.init)
            guard let last = parts.last else {
                // "With Tom Hanks" asks for nothing by itself.
                if words.isEmpty, !isBeforeWith {
                    return
                }
                return nil
            }
            guard mediaWords.contains(last) else {
                return nil
            }
            if CreditedPeople.isRequest(words) {
                return
            }

            guard SearchPlanLexicon.endsLikePersonsWork(normalized), !SearchPlanLexicon.isMovieTitle(text),
                  NaturalLanguageSearchPlanGenerator.origin(prompt: text, normalized: normalized) == nil
            else {
                return nil
            }
            let certain = NaturalLanguageSearchPlanGenerator.structuralPeople(prompt: text, normalized: normalized)
            self.isNameCertain = !certain.isEmpty
            self.name = certain.first
                ?? NaturalLanguageSearchPlanGenerator.uncertainName(prompt: text, normalized: normalized)
            if name == nil {
                return nil
            }
        }

    }

    private static let mediaWords: Set = ["movie", "movies", "film", "films"]

    /// Whether some words before "movies" only ask for them: "show me", "I'm looking
    /// for". No name ends in a word such as "for", unless it has a capital.
    private static func isRequest(_ words: ArraySlice<String>) -> Bool {
        let parts = words.map(SearchPlanLexicon.normalize)
        let head = parts.prefix(SearchPlanLexicon.wordsBeforeSlots(parts))
        guard !head.allSatisfy(ListRequest.isRequestWord) else {
            return true
        }
        guard let last = head.last, mediaWords.contains(last), let word = words.prefix(head.count - 1).last else {
            return false
        }
        return word.first?.isLowercase == true && ListRequest.isRequestWord(word)
    }

}

// MARK: - Phrases and the names after them

extension CreditedPeople {

    /// A phrase that a name follows, and the job it gives them.
    private struct Lead {

        let phrase: [String]
        var role: String?

    }

    private struct Clause {

        let lead: Lead
        let start: Int
        let name: String

        var credit: SearchPlan.CrewCredit? {
            lead.role.map {
                var credit = SearchPlan.CrewCredit(name: name, role: $0)
                credit.isRoleImplied = lead.phrase == ["by"]
                return credit
            }
        }

    }

    /// Longer phrases first, so that "with music by" is not "with" and a name.
    private static let leads = [
        "written and directed by", "directed and written by", "with music by",
        "directed by", "written by", "music by", "scored by", "composed by",
        "starring", "featuring", "with", "by"
    ].map { phrase in
        Lead(
            phrase: phrase.split(separator: " ").map(String.init),
            role: ["directed and written by", "by"].contains(phrase)
                ? "Director" : SearchPlanLexicon.namedCrewRole(phrase)
        )
    }

    /// Words that can rule out the person who follows: "not directed by Michael Bay".
    private static let negations: Set = ["not", "never", "no", "without", "except", "excluding"]

    private static func clauses(in words: [String]) -> [Clause] {
        let normalized = words.map(SearchPlanLexicon.normalize)
        guard !normalized.contains(where: { negations.contains($0) || $0.hasSuffix("n't") }) else {
            return []
        }
        var found: [(lead: Lead, start: Int)] = []
        var index = 0
        while index < words.count {
            if let lead = lead(at: index, in: words, normalized: normalized, isFirst: found.isEmpty) {
                found.append((lead, index))
                index += lead.phrase.count
            } else {
                index += 1
            }
        }
        return found.indices.map { position in
            let (lead, start) = found[position]
            let end = position + 1 < found.count ? found[position + 1].start : words.count
            return Clause(lead: lead, start: start, name: name(in: words[(start + lead.phrase.count) ..< end]))
        }
    }

    private static func lead(at index: Int, in words: [String], normalized: [String], isFirst: Bool) -> Lead? {
        guard let lead = leads.first(where: { normalized[index...].starts(with: $0.phrase) }) else {
            return nil
        }
        switch lead.phrase {
        case ["by"]:
            // "Movies by" somebody, and not "songs by" them.
            return index > 0 && mediaWords.contains(normalized[index - 1]) ? lead : nil
        case ["with"] where !(isFirst && isRequest(words[..<index])):
            return isName(after: index, in: words) ? lead : nil
        default:
            return lead
        }
    }

    /// Whether a "with" that comes after a name is followed by another, and not by
    /// "good ratings" or "English subtitles". The capitals say so, or two words in a
    /// prompt that has no capitals.
    private static func isName(after index: Int, in words: [String]) -> Bool {
        let rest = words[(index + 1)...]
        let end = rest.indices.first { position in
            leads.contains { rest[position...].map(SearchPlanLexicon.normalize).starts(with: $0.phrase) }
        }
        let name = name(in: rest[..<(end ?? rest.endIndex)])
        let parts = name.split(separator: " ")
        guard let first = parts.first, let last = parts.last,
              !SearchPlanLexicon.articles.contains(first.lowercased())
        else {
            return false
        }
        // A keyboard gives the first word a capital, and "I" always has one.
        let hasCapitals = words.dropFirst().contains { $0 != "I" && $0.contains(where: \.isUppercase) }
        return hasCapitals
            ? first.first?.isUppercase == true && last.first?.isUppercase == true
            : parts.count > 1 && RuntimeRatingParser.minRating("with \(name)") == nil
    }

    /// The name at the start of some words, without the "and" that joins it to the next
    /// phrase.
    private static func name(in words: ArraySlice<String>) -> String {
        var name = TitleExtractor.personName(from: words.joined(separator: " "), strippingLeads: [])
            .split(separator: " ")
        while let last = name.last, ["and", "&"].contains(last.lowercased()) {
            name.removeLast()
        }
        return name.joined(separator: " ").trimmingCharacters(in: SearchPlanLexicon.edgePunctuation)
    }

}
