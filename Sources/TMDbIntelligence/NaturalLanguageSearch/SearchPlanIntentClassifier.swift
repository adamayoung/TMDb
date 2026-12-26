//
//  SearchPlanIntentClassifier.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Decides the ``SearchPlan/Intent`` for a prompt, or `nil` to abstain.
///
/// This is the seam where a future Core ML text classifier can replace the
/// rule-based implementation without changing the rest of the planner.
///
protocol IntentClassifying: Sendable {

    ///
    /// Classifies a prompt's intent.
    ///
    /// - Parameter prompt: The natural-language prompt.
    ///
    /// - Returns: The intent, or `nil` to abstain (let the fallback decide).
    ///
    func classify(_ prompt: String) -> SearchPlan.Intent?

}

///
/// A deterministic, rule-based ``IntentClassifying`` for the v1 intent set:
/// `find`, `byPerson`, `castOf`, `crewRole`, `similar`, `list`, and `browse` for a
/// list narrowed by a date or runtime.
///
/// It detects each high-precision intent "family" from lexical cues. Exactly one
/// family → that intent; more than one (mixed intent) → abstain; none → `find`
/// for a bare query, or abstain when discover/mood cues are present. A prompt whose
/// genre or mood is understood never gets here: ``GenreRequest`` reads it first.
///
struct RuleBasedIntentClassifier: IntentClassifying {

    func classify(_ prompt: String) -> SearchPlan.Intent? {
        let text = SearchPlanLexicon.normalize(prompt)
        guard !text.isEmpty else {
            return nil
        }

        if SimilarPrompt.isSomethingLikeTitle(prompt) {
            return .find
        }

        var families: [SearchPlan.Intent] = []
        let isSimilar = SearchPlanLexicon.isSimilar(text) || SimilarPrompt.isComparison(prompt)
        if let intent = listIntent(prompt: prompt, text: text, isSimilar: isSimilar) {
            guard intent != .byPerson else {
                return intent
            }
            families.append(intent)
        }
        if isSimilar { families.append(.similar) }
        if SearchPlanLexicon.isCastOf(text) { families.append(.castOf) }
        if SearchPlanLexicon.crewRoleJob(in: text) != nil { families.append(.crewRole) }
        if isByPerson(prompt: prompt, text: text) { families.append(.byPerson) }

        if families.count == 1 {
            return families[0]
        }
        if families.count > 1 {
            // Mixed intent ("cast of movies like X") — abstain rather than guess.
            return nil
        }

        return intentWithoutCue(prompt: prompt, text: text)
    }

    /// The intent of a prompt no family matches. A bare title/name is `find`;
    /// anything with discover/mood cues (genre, decade, runtime, rating, mood) is
    /// not, unless it is a title with a question after it ("Family Guy cast").
    private func intentWithoutCue(prompt: String, text: String) -> SearchPlan.Intent? {
        if let question = ClosingQuestion(prompt) {
            return question.intent
        }
        return SearchPlanLexicon.hasDiscoverCue(Self.droppingTitleWords(prompt)) ? nil : .find
    }

    /// Cues that with a capital are mostly in titles: "Unsolved Mysteries".
    private static let titleWords: Set = ["Mysteries", "Romances"]

    private static func droppingTitleWords(_ prompt: String) -> String {
        SearchPlanLexicon.normalize(
            prompt.split(whereSeparator: \.isWhitespace).map(String.init)
                .filter { !titleWords.contains($0) }.joined(separator: " ")
        )
    }

    /// What a list cue asks for. Alongside a genre ("highly rated documentaries") it is
    /// a browse query, not a curated list, and ``GenreRequest`` reads it. Pure list cues fire
    /// `.list`, and one narrowed by a date or runtime ("popular movies from the 90s")
    /// fires `.browse`, because the curated lists cannot be filtered. Beside a person
    /// ("popular movies with Tom Hanks") the cue only describes their films, and
    /// "highly rated movies like Inception" only wants a high rating.
    private func listIntent(prompt: String, text: String, isSimilar: Bool) -> SearchPlan.Intent? {
        guard let kind = SearchPlanLexicon.listKind(in: text), !SearchPlanLexicon.hasGenre(text) else {
            return nil
        }
        if ListRequest.personPrompt(in: prompt) != nil {
            return .byPerson
        }
        if isSimilar, kind == .topRated {
            return nil
        }
        return SearchPlanLexicon.isFilteredList(text) ? .browse : .list
    }

    /// Whether the prompt asks for a person's work, rather than ending in "movie"
    /// because a title does ("Bee Movie", "cast of The LEGO Movie").
    private func isByPerson(prompt: String, text: String) -> Bool {
        if CreditedPeople(prompt) != nil {
            return true
        }
        guard SearchPlanLexicon.isByPerson(text) else {
            return false
        }

        let titleLeads = SearchPlanLexicon.titleLeads(in: text)
        guard !titleLeads.isEmpty else {
            return !SearchPlanLexicon.isMovieTitle(prompt)
        }
        if SearchPlanLexicon.hasPersonLead(text) {
            return true
        }

        // Only the words after the lead can name a person ("cast of Tom Hanks
        // movies"), and "the movie" in front of a title is already set aside.
        let title = TitleExtractor.title(from: prompt, strippingLeads: titleLeads)
        let normalizedTitle = SearchPlanLexicon.normalize(title)
        return !SearchPlanLexicon.isMovieTitleAfterLead(title)
            && !SearchPlanLexicon.isSeriesTitleAfterLead(title)
            && (SearchPlanLexicon.endsLikePersonsWork(normalizedTitle)
                || SearchPlanLexicon.isOnlyMediaWord(normalizedTitle))
    }

}
