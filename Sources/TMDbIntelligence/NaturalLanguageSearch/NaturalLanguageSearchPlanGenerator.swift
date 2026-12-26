//
//  NaturalLanguageSearchPlanGenerator.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The deterministic planner: rule-based intent classification + span-bounded
/// entity extraction (people from the prompt's shape, then name recognition;
/// titles via lead-phrase stripping) + slot parsing. Pure and synchronous;
/// dependencies are injected so it is testable on every platform with mocks.
///
/// Honours the executor's contracts: `find`/`similar` emit empty `people`; every
/// plan is in scope; `find` carries the prompt as `title`; an intent whose
/// mandatory slot cannot be extracted abstains (returns `nil`).
///
struct NaturalLanguageSearchPlanGenerator: DeterministicSearchPlanning {

    private let classifier: any IntentClassifying
    private let personExtractor: any PersonNameExtracting
    private let languageDetector: any PromptLanguageDetecting

    init(
        classifier: some IntentClassifying,
        personExtractor: some PersonNameExtracting,
        languageDetector: some PromptLanguageDetecting
    ) {
        self.classifier = classifier
        self.personExtractor = personExtractor
        self.languageDetector = languageDetector
    }

    func confidentPlan(for prompt: String) -> SearchPlan? {
        // Every word of a request but a name is English, so only a name leaves a
        // language to detect: "Beste Nederlandse films".
        if let request = TitleRequest(prompt), let plan = request.plan {
            let isEnglish = request.names.isEmpty || !languageDetector.isConfidentlyNonEnglish(prompt)
            return request.isCertain && isEnglish ? plan : nil
        }

        // The classifier and lexicon are English-only. A confidently non-English
        // prompt would be mis-parsed and silently emitted as a literal `find`, so
        // abstain and let the multilingual fallback (or a plain search) handle it.
        guard !languageDetector.isConfidentlyNonEnglish(prompt) else {
            return nil
        }
        let prompt = SearchPlanLexicon.droppingCourtesy(prompt)

        // The classifier gets the prompt as typed, because it reads capitals.
        guard let intent = classifier.classify(prompt) else {
            return nil
        }
        let normalized = SearchPlanLexicon.normalize(prompt)

        switch intent.kind {
        case .find:
            return findPlan(prompt: prompt)

        case .list:
            return listPlan(prompt: prompt, normalized: normalized)

        case .castOf:
            return closingQuestionPlan(prompt: prompt)
                ?? titlePlan(.castOf, extraction: Self.titleExtraction(
                    from: prompt,
                    strippingLeads: SearchPlanLexicon.castLeads
                ))

        case .crewRole:
            return closingQuestionPlan(prompt: prompt) ?? crewRolePlan(prompt: prompt, normalized: normalized)

        case .similar:
            var plan = similarPlan(prompt)
            plan?.promptAsTitle = promptAsTitle(prompt, normalized: normalized)
            return plan

        case .byPerson:
            return byPersonPlan(prompt: prompt, normalized: normalized)

        case .browse, .mood:
            return nil
        }
    }

    /// Reads "tom hanks movies" and "Lord of the Rings movies" as a name. The first
    /// looks the same as "time travel movies", and the second as "The Best movies",
    /// which the fallback answers better, so neither is a confident plan. A single
    /// word is left out as it is mostly a description ("zombie movies").
    func tentativePlan(for prompt: String) -> SearchPlan? {
        guard let request = TitleRequest(prompt), !request.isCertain,
              !languageDetector.isConfidentlyNonEnglish(prompt)
        else {
            return nil
        }
        return request.plan
    }

    private func findPlan(prompt: String) -> SearchPlan? {
        let title = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            return nil
        }
        return SearchPlan(intent: .find, title: title)
    }

    private func listPlan(prompt: String, normalized: String) -> SearchPlan? {
        guard let kind = SearchPlanLexicon.listKind(in: normalized) else {
            return nil
        }
        let mediaType = SearchPlanLexicon.mediaType(in: normalized)
        return SearchPlan(
            intent: .list,
            mediaType: mediaType,
            title: ListRequest.mayBeTitle(prompt) ? prompt.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            // Upcoming series come from discover, which takes a date. The curated
            // lists do not.
            date: kind == .upcoming && mediaType == .tv ? RelativeDateParser.parse(normalized) : nil,
            list: kind
        )
    }

    private func similarPlan(_ prompt: String) -> SearchPlan? {
        SimilarPrompt(prompt).flatMap { $0.hasUnreadListWord ? nil : $0.plan }
    }

    private func crewRolePlan(prompt: String, normalized: String) -> SearchPlan? {
        guard let role = SearchPlanLexicon.crewRoleJob(in: normalized) else {
            return nil
        }
        var plan = titlePlan(
            .crewRole,
            extraction: Self.titleExtraction(from: prompt, strippingLeads: [role.lead]),
            crewRole: role.job
        )
        plan?.promptAsTitle = promptAsTitle(prompt, normalized: normalized)
        return plan
    }

    private func closingQuestionPlan(prompt: String) -> SearchPlan? {
        guard let question = ClosingQuestion(prompt) else {
            return nil
        }
        var plan = titlePlan(question.intent, extraction: question.title, crewRole: question.crewRole)
        plan?.promptAsTitle = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        return plan
    }

    /// The prompt, when the phrase it begins with also begins titles.
    private func promptAsTitle(_ prompt: String, normalized: String) -> String? {
        SearchPlanLexicon.beginsLikeTitle(normalized) ? prompt.trimmingCharacters(in: .whitespacesAndNewlines) : nil
    }

    private func byPersonPlan(prompt: String, normalized: String) -> SearchPlan? {
        // The prompt's shape comes first because name recognition cuts, pads and
        // splits names ("Michael" for "Michael B. Jordan"). Recognition finds the
        // names the shape cannot, as in "something Bruce Willis has done", and the
        // second one in "movies starring Tom Hanks with Meg Ryan set in New York".
        // There it gives the first name whole, so it has not cut that one.
        var people = Self.structuralPeople(prompt: prompt, normalized: normalized)
        let recognised = personExtractor.people(in: prompt)
        if people.allSatisfy(recognised.contains), recognised.count > people.count {
            people = recognised
        }
        guard !people.isEmpty else {
            return nil
        }
        // byPerson runs through the discover path, which honours rating and
        // runtime constraints, so a prompt like "movies with Tom Hanks that are
        // critically acclaimed" keeps them. A directing or writing lead ("films
        // directed by X") sets a crew role so the executor returns their work rather
        // than their appearances.
        let crewRole = SearchPlanLexicon.crewRoleForByPerson(normalized)
        let runtime = RuntimeRatingParser.runtime(normalized)
        var plan = SearchPlan(
            intent: .byPerson,
            mediaType: titleMediaType(normalized),
            people: people,
            crewRole: crewRole?.role,
            date: RelativeDateParser.parse(normalized),
            runtimeMinMinutes: runtime.min,
            runtimeMaxMinutes: runtime.max,
            minRating: RuntimeRatingParser.minRating(normalized),
            list: SearchPlanLexicon.listKind(in: normalized)
        )
        plan.isCrewRoleImplied = crewRole?.isImplied ?? false
        plan.separateCrew(namedIn: prompt)
        return plan
    }

    /// Reads a person's name from the prompt's structure: the text following a
    /// lead ("directed by X") or preceding a suffix ("Scarlett Johansson films").
    static func structuralPeople(prompt: String, normalized: String) -> [String] {
        if SearchPlanLexicon.byPersonPrefixes.contains(where: { normalized.hasPrefix($0) }) {
            let name = TitleExtractor.personName(from: prompt, strippingLeads: SearchPlanLexicon.byPersonPrefixes)
            return name.isEmpty ? [] : [name]
        }
        guard let name = wordsBeforeSuffix(prompt: prompt, normalized: normalized) else {
            return []
        }
        // "Best Tom Hanks movies" asks for Tom Hanks and "Top Gun movies" does
        // not ask for a person called Gun. Only TMDb can tell, so the words in
        // front stay in the name for the executor, and are set aside here only
        // to see whether a name follows them at all ("Best movies").
        let core = TitleExtractor.droppingRequestWords(name)
        // In the bare suffix form ("Scarlett Johansson films") there is no lead
        // vouching for a person, so require a proper-noun initial to avoid
        // inventing a person from a common noun ("superhero movies"), and
        // refuse an article, which names do not contain ("The Hobbit movies").
        guard let first = core.first, first.isUppercase,
              // "French and Italian movies".
              !SearchPlanExecutor.splittingNames(core).allSatisfy({ SearchPlanLexicon.origin($0) != nil }),
              !SearchPlanLexicon.contains(
                  SearchPlanLexicon.normalize(core),
                  anyOf: Array(SearchPlanLexicon.articles)
              )
        else {
            return []
        }
        return [name]
    }

    /// A decade can only say which release is meant here, so it is left in the title
    /// for the executor to look for "I Love the 80s" first.
    private static func titleExtraction(
        from prompt: String,
        strippingLeads leads: [String]
    ) -> TitleExtractor.Extraction {
        TitleExtractor.extract(from: prompt, strippingLeads: leads, keepingClosingDecade: true)
    }

    private func titlePlan(
        _ intent: SearchPlan.Intent,
        extraction: TitleExtractor.Extraction,
        crewRole: String? = nil
    ) -> SearchPlan? {
        guard !extraction.title.isEmpty else {
            return nil
        }
        // The other slots are read from the words around the title, never from the
        // title itself ("Blade Runner 2049", "The Truman Show").
        let context = SearchPlanLexicon.normalize(extraction.context)
        // Only `date` is wired here: it picks between releases of the same name
        // ("who directed Dune in 1984"). Genre, runtime and rating are not used by
        // cast and crew questions, so they are left out rather than set dead.
        return SearchPlan(
            intent: intent,
            mediaType: extraction.isMarkedAsMovie ? .movie : titleMediaType(context),
            title: extraction.title,
            crewRole: crewRole,
            date: RelativeDateParser.parse(context)
        )
    }

    /// Title-bearing intents only distinguish movie vs TV (never person).
    private func titleMediaType(_ normalized: String) -> SearchPlan.MediaType? {
        SearchPlanLexicon.asksForTVSeries(normalized) ? .tv : nil
    }

}
