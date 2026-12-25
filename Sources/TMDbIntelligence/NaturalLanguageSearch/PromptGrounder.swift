//
//  PromptGrounder.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Re-grounds a language-model-produced ``SearchPlan`` against the prompt so the
/// model cannot inject entities the user never wrote.
///
/// Runs ONLY on fallback (model) output, never on the deterministic planner's
/// output. String operands the user could only have named literally (title,
/// people, companies, exclusions) are dropped unless they appear in the prompt.
/// Gazetteer-derived fields (genres, crew role) are left as-is — a canonical
/// "Science Fiction" need not be a substring of "sci-fi".
///
/// The date, runtime and rating are read from the prompt with the parsers the
/// deterministic planner uses, and the model's are ignored. It fills in every
/// optional field, so most of its plans carry a date nobody asked for.
///
enum PromptGrounder {

    static func ground(_ plan: SearchPlan, prompt: String) -> SearchPlan {
        let haystack = SearchPlanLexicon.normalize(prompt)
        func present(_ value: String) -> Bool {
            let trimmed = SearchPlanLexicon.normalize(value)
            // Word-boundary match so a short hallucinated title ("It", "Us") can't
            // pass by appearing inside an unrelated word ("criterion", "music").
            return !trimmed.isEmpty && SearchPlanLexicon.contains(haystack, trimmed)
        }
        let title = plan.title.flatMap { present($0) ? $0 : nil }
        let filters = filterWords(in: haystack, intent: plan.intent, title: title)

        return SearchPlan(
            intent: plan.intent,
            // Out-of-scope prompts deliberately degrade to a plain search (matching
            // the deterministic path, which never throws for OOS in v1) rather than
            // surfacing an error, so the model's scope verdict is not propagated.
            isInScope: true,
            mediaType: plan.mediaType,
            title: title,
            people: plan.people.filter(present),
            crewRole: plan.crewRole.flatMap(nonBlank),
            genres: plan.genres,
            excludeTitles: plan.excludeTitles.filter(present),
            companies: plan.companies.filter(present),
            moodTerm: plan.moodTerm.flatMap(nonBlank),
            date: RelativeDateParser.parse(filters),
            runtimeMaxMinutes: RuntimeRatingParser.runtimeMaxMinutes(filters),
            minRating: RuntimeRatingParser.minRating(filters),
            list: plan.list
        )
    }

    /// The model writes "" for a field that does not apply instead of leaving it out.
    private static func nonBlank(_ value: String) -> String? {
        value.allSatisfy(\.isWhitespace) ? nil : value
    }

    /// The part of a normalized prompt that can hold a date, runtime or rating.
    ///
    /// A question about one title does not include the title, so "2049" in "who
    /// shot Blade Runner 2049" is not a year. Other intents keep the whole prompt,
    /// because the model may repeat all of it as the title.
    private static func filterWords(in prompt: String, intent: SearchPlan.Intent, title: String?) -> String {
        guard let title, [.castOf, .crewRole, .similar].contains(intent) else {
            return prompt
        }
        return " \(prompt) "
            .replacingOccurrences(of: " \(SearchPlanLexicon.normalize(title)) ", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

}
