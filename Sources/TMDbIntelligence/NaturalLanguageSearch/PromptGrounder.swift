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
/// "Science Fiction" need not be a substring of "sci-fi". Titles like another one are
/// filtered by the genre and mood, and so are lists, so there the prompt must have one.
///
/// The date, runtime and rating are read from the prompt with the parsers the
/// deterministic planner uses. The model fills in every optional field, so most
/// of its plans carry a date nobody asked for. Only a rating the prompt gives as
/// a number is taken from it.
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
        let title = plan.title.flatMap { title in
            present(title) && !(plan.intent == .similar && isPointer(title, in: prompt)) ? title : nil
        }
        let excludeTitles = plan.excludeTitles.filter(present)
        let filters = filterWords(in: haystack, titles: excludeTitles + [title].compactMap(\.self))
        let similarFilters = SimilarPrompt.deniesList(filters) ? "" : filters
        let isNarrowed = [.similar, .list].contains(plan.intent)
        let runtime = RuntimeRatingParser.runtime(filters)

        var grounded = SearchPlan(
            intent: plan.intent,
            // Out-of-scope prompts deliberately degrade to a plain search (matching
            // the deterministic path, which never throws for OOS in v1) rather than
            // surfacing an error, so the model's scope verdict is not propagated.
            isInScope: true,
            mediaType: plan.mediaType,
            // The executor looks a list plan's title up before it gives the list, so
            // one that only repeats "best movies" must not get that far.
            title: plan.intent == .list && !ListRequest.mayBeTitle(prompt) ? nil : title,
            people: plan.people.filter(present),
            crewRole: plan.crewRole.flatMap(nonBlank),
            crew: plan.crew.filter { present($0.name) },
            genres: !isNarrowed || SearchPlanLexicon.hasGenre(filters) ? plan.genres : [],
            excludeTitles: excludeTitles,
            companies: plan.companies.filter(present),
            moodTerm: !isNarrowed || SearchPlanLexicon.hasMood(filters)
                ? plan.moodTerm.flatMap(nonBlank) : nil,
            date: RelativeDateParser.parse(filters),
            runtimeMinMinutes: runtime.min,
            runtimeMaxMinutes: runtime.max,
            minRating: minRating(in: filters, generated: plan.minRating),
            // Beside a person a list narrows their films, so one the model filled in
            // unasked would hide most of them. A title can have a list word in it.
            list: plan.intent == .list
                ? plan.list : SearchPlanLexicon.listKind(in: plan.intent == .similar ? similarFilters : haystack)
        )
        grounded.isCrewRoleImplied = grounded.crewRole == "Director"
            && SearchPlanLexicon.crewRoleForByPerson(haystack)?.isImplied == true
        grounded.separateCrew(namedIn: prompt)
        return grounded
    }

    /// Whether the title is only the "it" of "more movies like it". The model may
    /// capitalise it, so what the prompt has decides.
    private static func isPointer(_ title: String, in prompt: String) -> Bool {
        SimilarPrompt.isPronoun(title)
            || (SimilarPrompt.isPronoun(title.lowercased()) && SimilarPrompt(prompt) == nil)
    }

    /// The model writes "" for a field that does not apply instead of leaving it out.
    private static func nonBlank(_ value: String) -> String? {
        value.allSatisfy(\.isWhitespace) ? nil : value
    }

    /// The words of a normalized prompt that can hold a date, runtime or rating.
    ///
    /// Titles are left out, so "2049" in "who shot Blade Runner 2049" and "1917"
    /// in "war movies except 1917" are not years. The model may repeat the whole
    /// prompt as the title, so a filter at the end of a title is kept, and so is
    /// a prompt that has nothing but the title in it.
    private static func filterWords(in prompt: String, titles: [String]) -> String {
        let remaining = titles.reduce(" \(prompt) ") { words, title in
            let name = TitleExtractor.title(from: title, strippingLeads: [])
            return words.replacingOccurrences(of: " \(SearchPlanLexicon.normalize(name)) ", with: " ")
        }
        .trimmingCharacters(in: .whitespaces)
        return remaining.isEmpty ? prompt : remaining
    }

    /// A rating the parser reads, or the model's when the prompt gives that number
    /// some other way ("at least 8 stars").
    ///
    /// A runtime gets no such allowance: the model gives "over 90 minutes" as a
    /// maximum of 90.
    private static func minRating(in words: String, generated: Double?) -> Double? {
        let numbers = words.split(separator: " ").compactMap { Double($0) }
        return RuntimeRatingParser.minRating(words) ?? generated.flatMap { numbers.contains($0) ? $0 : nil }
    }

}
