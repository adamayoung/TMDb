//
//  SearchPlanExecutor+WeighedNames.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// What the names in a plan stand for.
struct WeighedNames {

    /// The plan without the names that are not people's.
    var plan: SearchPlan

    /// The people already found, by the name the plan has for them.
    var people: [String: PersonListItem] = [:]

    /// The companies of the studios, any of which will do.
    var studioIDs: [Company.ID] = []

    /// The titles, or the films of a series, that the names are.
    var titles: TitleSearch?

}

extension SearchPlan {

    /// Whether the plan asks for enough to answer without the name in it: the popular
    /// list in "popular X movies", or every comedy in "X comedies".
    var isAnswerableWithoutName: Bool {
        intent == .similar || list != nil || !genres.isEmpty || moodTerm != nil
    }

}

extension SearchPlanExecutor {

    /// Finds out what each name in a plan stands for.
    ///
    /// "X movies" has the shape of a person's work, but X may be a title ("Rocky
    /// movies"), a studio ("Marvel movies") or a series of films ("James Bond movies").
    /// Each name is weighed by itself, whatever else the prompt has.
    ///
    /// - Parameters:
    ///   - plan: The plan.
    ///   - prompt: The prompt it was made from, which says how each name is related to
    ///     the titles. Without it a name is only weighed when it is the only one.
    ///   - degradations: Receives a note for each name nobody has.
    ///
    func weighNames(
        in plan: SearchPlan,
        prompt: String?,
        into degradations: inout [SearchDegradation]
    ) async throws -> WeighedNames {
        let request = prompt.flatMap(TitleRequest.init)
        var names = WeighedNames(plan: plan)
        for name in plan.people {
            let written = request?.name(name)
            guard let question = question(about: name, written: written, in: plan, prompt: prompt) else {
                continue
            }
            if let title = written?.longText, let titles = try await titles(called: title, for: plan) {
                names.dropRequestWords(of: request)
                names.add(.titles(titles, isAlsoPerson: true), for: name)
                continue
            }
            try await weigh(name, as: question, request: request, in: &names, into: &degradations)
        }
        for credit in plan.crew where credit.isRoleImplied {
            let question = NameQuestion(mediaType: plan.mediaType, isMaker: true, isOptional: true)
            if case .studio(let ids) = try await reading(of: credit.name, as: question) {
                names.plan.crew.removeAll { $0 == credit }
                names.studioIDs += ids
            }
        }
        return names
    }

    /// What is open about a name, or nil when the prompt says that it is a person's.
    private func question(
        about name: String,
        written: TitleRequest.Name?,
        in plan: SearchPlan,
        prompt: String?
    ) -> NameQuestion? {
        let isOnlyName = plan.people.count == 1 && plan.crew.isEmpty
        let saysPerson = prompt.map(SearchPlanLexicon.saysNameIsPersons) == true
        let relation = written?.relation
            ?? (isOnlyName && !saysPerson && plan.crewRole == nil ? .any : .cast)
        guard relation == .any || relation == .maker else {
            return nil
        }
        // A plan the language model made can name the studio as a company too.
        let mayBeStudio = plan.companies.allSatisfy { $0 == name }
        let isBesideTitle = plan.intent == .similar
        let isBesideGenre = !plan.genres.isEmpty || plan.moodTerm != nil
        let hasOtherPart = plan.date != nil || plan.originalLanguage != nil || plan.originCountry != nil
        return NameQuestion(
            mediaType: plan.mediaType,
            isMaker: relation == .maker,
            crewRole: relation == .maker ? plan.crewRole : nil,
            mayBeStudio: mayBeStudio,
            isOptional: plan.isAnswerableWithoutName || !isOnlyName || (written?.isCertain == false && hasOtherPart),
            isLoneWord: relation == .any && !name.contains(" ") && (isBesideGenre || isBesideTitle),
            isBesideTitle: isBesideTitle
        )
    }

    private func weigh(
        _ name: String,
        as question: NameQuestion,
        request: TitleRequest?,
        in names: inout WeighedNames,
        into degradations: inout [SearchDegradation]
    ) async throws {
        if let reading = try await reading(of: name, as: question) {
            if reading.titles != nil, TitleExtractor.droppingRequestWords(name) != name {
                names.dropRequestWords(of: request)
            }
            names.add(reading, for: name)
            if case .titles(_, isAlsoPerson: false) = reading {
                degradations.append(.unresolvedPerson(name))
            }
            return
        }
        // "Best Batman" asks for Batman, but only once nothing is called "Best Batman".
        let core = TitleExtractor.droppingRequestWords(name)
        if core != name, !core.isEmpty, let reading = try await reading(of: core, as: question) {
            names.add(reading, for: name)
            return
        }
        // "Korean Netflix" is written like "American Pie".
        if let (origin, rest) = SearchPlanLexicon.splittingOrigin(name),
           names.plan.originalLanguage == nil, names.plan.originCountry == nil,
           let reading = try await reading(of: rest, as: question) {
            names.plan.setOrigin(origin)
            names.add(reading, for: name)
            return
        }
        // "Marvel and Pixar" is two names, but only once nothing has the whole of it.
        // Those of people are found later, where what nobody has is reported.
        let parts = Self.splittingNames(name)
        for part in parts where parts.count > 1 {
            let reading = try await reading(of: part, as: question)
            if let reading, !reading.isPerson {
                names.add(reading, for: name)
                let others = parts.filter { $0 != part }.joined(separator: " and ")
                names.plan.people.append(others)
                try await weigh(others, as: question, request: nil, in: &names, into: &degradations)
                return
            }
        }
        if question.isLoneWord {
            names.plan.people.removeAll { $0 == name }
            degradations.append(.unresolvedPerson(name))
        }
    }

    /// The titles that have the whole of some words for a name, such as "Top Gun".
    private func titles(called title: String, for plan: SearchPlan) async throws -> TitleSearch? {
        let found = try await searchTitles(title, mediaType: plan.mediaType)
        return NameEvidence.titles(found, name: title) == nil ? nil : found
    }

}

private extension WeighedNames {

    mutating func add(_ reading: NameReading, for name: String) {
        switch reading {
        case .person(let person):
            people[name] = person
            return
        case .studio(let ids):
            studioIDs += ids
        case .titles(let found, _):
            var titles = titles ?? TitleSearch()
            titles.movies += found.movies
            titles.tvSeries += found.tvSeries
            self.titles = titles
        }
        plan.people.removeAll { $0 == name }
    }

    /// Leaves out what "Top" and "New" would ask for, once they turn out to be in the
    /// title: "Top Gun", "New Girl".
    mutating func dropRequestWords(of request: TitleRequest?) {
        guard let request else {
            return
        }
        plan.minRating = request.statedRating
        plan.date = request.statedDate
    }

}
