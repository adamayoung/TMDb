//
//  SearchPlanExecutor+People.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The TV series a person has worked on, most relevant first.
///
struct PersonTVSeries: Equatable {

    /// The series they appear in.
    let cast: [TVSeriesListItem]

    /// The series they have a crew credit on.
    let crew: [TVSeriesListItem]

}

extension PersonListItem {

    /// Whether TMDb knows this person for acting. Someone with no department
    /// recorded is taken for an actor, as most people in TMDb are.
    var isActor: Bool {
        knownForDepartment == nil || knownForDepartment == "Acting"
    }

}

extension SearchPlanExecutor {

    ///
    /// Finds the people a plan names.
    ///
    /// - Parameters:
    ///   - names: The names, as the prompt gave them.
    ///   - crewRole: The job the plan asks about, which decides between two people
    ///     of one name.
    ///   - mediaType: The kind of title the plan asks for, which is where a name
    ///     that may be a title is looked up.
    ///   - mustBeKnown: Whether a word that finds only somebody obscure is not taken
    ///     for a name.
    ///   - known: The people already found, by name.
    ///   - degradations: Receives a note for each name nobody has.
    ///
    func resolvePeople(
        _ names: [String],
        crewRole: String? = nil,
        mediaType: SearchPlan.MediaType? = nil,
        mustBeKnown: Bool = false,
        known: [String: PersonListItem] = [:],
        into degradations: inout [SearchDegradation]
    ) async throws -> [PersonListItem] {
        var people: [PersonListItem] = []
        for name in names {
            if let person = known[name] {
                people.append(person)
                continue
            }
            let found = try await self.people(named: name, crewRole: crewRole, mediaType: mediaType)
            if mustBeKnown, found.people.count == 1, !Self.isKnownPerson(found.people[0], named: name) {
                degradations.append(.unresolvedPerson(name))
                continue
            }
            people += found.people
            degradations += found.missing.map(SearchDegradation.unresolvedPerson)
        }

        return people
    }

    /// The people a plan names, with those already found for it.
    func people(
        for plan: SearchPlan,
        known: [String: PersonListItem],
        into degradations: inout [SearchDegradation]
    ) async throws -> [PersonListItem] {
        let isAnswerableWithoutThem = plan.isAnswerableWithoutName || plan.people.count + plan.crew.count > 1
        return try await resolvePeople(
            plan.people,
            crewRole: plan.crewRole,
            mediaType: plan.mediaType,
            mustBeKnown: plan.list != nil
                || (isAnswerableWithoutThem && (plan.crewRole == nil || plan.isCrewRoleImplied)),
            known: known,
            into: &degradations
        )
    }

    /// The people one name from a prompt stands for, and the parts of it nobody
    /// has. The whole name is tried first, so less is read into it only when
    /// TMDb knows nobody called that.
    private func people(
        named name: String,
        crewRole: String?,
        mediaType: SearchPlan.MediaType?
    ) async throws -> (people: [PersonListItem], missing: [String]) {
        if let person = try await person(named: name, crewRole: crewRole) {
            return ([person], [])
        }

        // "Best Tom Hanks" asks for Tom Hanks. "Top Gun" does not ask for a person
        // called Gun, so a title of the whole name is ruled out before the words
        // in front are dropped.
        var names = name
        let core = TitleExtractor.droppingRequestWords(name)
        if core != name, !core.isEmpty {
            guard try await !isTitle(name, mediaType: mediaType) else {
                return ([], [name])
            }
            if let person = try await person(named: core, crewRole: crewRole) {
                return ([person], [])
            }
            names = core
        }

        // "Tom Hanks and Meg Ryan" is two names, but only once nobody turns out
        // to have the whole of it as theirs.
        let parts = Self.splittingNames(names)
        guard parts.count > 1 else {
            return try await recognisedPeople(in: names, crewRole: crewRole, mediaType: mediaType) ?? ([], [name])
        }
        var people: [PersonListItem] = []
        var missing: [String] = []
        for part in parts {
            if let person = try await person(named: part, amongNames: parts, crewRole: crewRole) {
                people.append(person)
            } else if let found = try await recognisedPeople(in: part, crewRole: crewRole, mediaType: mediaType) {
                people += found.people
                missing += found.missing
            } else {
                missing.append(part)
            }
        }
        return (people, missing)
    }

    /// The person one of several names stands for. In "Tom Hanks and dogs" the
    /// capitals say that "dogs" is not a name, so a word without one counts only
    /// when it is the whole of somebody's name: "Tom Hanks and meg ryan". Without
    /// any capitals to go by, "vampires and werewolves" still finds two people, so
    /// there they have to be known: "denzel and zendaya".
    private func person(
        named name: String,
        amongNames names: [String],
        crewRole: String?
    ) async throws -> PersonListItem? {
        let person = try await person(named: name, crewRole: crewRole)
        guard let person, !name.contains(where: \.isUppercase) else {
            return person
        }
        let isName = names.contains { $0.contains(where: \.isUppercase) }
            ? TitleMatch(title: person.name, query: name) == .exact
            : Self.isKnownPerson(person, named: name)
        return isName ? person : nil
    }

    /// The people name recognition finds in a name nobody has, such as Sean
    /// Connery in "Sean Connery Bond". Nil when it finds none.
    ///
    /// Recognition is the last resort because it also cuts names that are right:
    /// it reads "Michael" in "Michael B. Jordan", and "John" in the title "John
    /// Wick".
    private func recognisedPeople(
        in name: String,
        crewRole: String?,
        mediaType: SearchPlan.MediaType?
    ) async throws -> (people: [PersonListItem], missing: [String])? {
        let recognised = personExtractor?.people(in: name) ?? []
        guard !recognised.isEmpty, recognised != [name], try await !isTitle(name, mediaType: mediaType) else {
            return nil
        }
        var people: [PersonListItem] = []
        var missing: [String] = []
        for recognisedName in recognised {
            guard let person = try await person(named: recognisedName, crewRole: crewRole) else {
                missing.append(recognisedName)
                continue
            }
            // Both halves of a name cut in two find the same person.
            if !people.contains(where: { $0.id == person.id }) {
                people.append(person)
            }
        }
        return people.isEmpty ? nil : (people, missing)
    }

    /// Whether TMDb has a film, or a series when the plan asks for TV, that is
    /// called this or begins with it. A title that only mentions the words does
    /// not count: "The Best of Tom Hanks" is not what "Best Tom Hanks" names.
    private func isTitle(_ name: String, mediaType: SearchPlan.MediaType?) async throws -> Bool {
        let found = try await searchTitles(name, mediaType: mediaType)
        let titles = found.movies.map(\.title) + found.tvSeries.map(\.name)
        return titles.contains { TitleMatch(title: $0, query: name) != .other }
    }

    /// TMDb's best match for a name. Where several people share that name and the
    /// plan asks about a job, the one known for that kind of work is meant:
    /// "directed by Steve McQueen" is the director, not the actor.
    func person(named name: String, crewRole: String?) async throws -> PersonListItem? {
        let matches = try await dataSource.searchPeople(query: name)
        guard let first = matches.first else {
            return nil
        }
        guard let department = Self.department(forCrewRole: crewRole) else {
            return first
        }

        let namesakes = matches.filter { $0.name.caseInsensitiveCompare(first.name) == .orderedSame }
        return namesakes.first { $0.knownForDepartment == department } ?? first
    }

    /// The names in "A and B", "A & B" and "A, B".
    static func splittingNames(_ names: String) -> [String] {
        names
            .replacingOccurrences(of: " & ", with: ",")
            .replacingOccurrences(of: " and ", with: ",", options: .caseInsensitive)
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .map { $0.lowercased().hasPrefix("and ") ? String($0.dropFirst(4)) : $0 }
            .filter { !$0.isEmpty }
    }

    /// The department TMDb files a crew role under, for the roles a prompt can
    /// ask for a person's work in.
    static func department(forCrewRole role: String?) -> String? {
        guard let role = role?.lowercased() else {
            return nil
        }
        let departments = [
            ("direct", "Directing"), ("writ", "Writing"), ("screenplay", "Writing"), ("author", "Writing"),
            ("compos", "Sound"), ("music", "Sound"), ("produc", "Production"),
            ("photograph", "Camera"), ("cinematograph", "Camera"), ("edit", "Editing")
        ]
        return departments.first { role.contains($0.0) }?.1
    }

}

// MARK: - A person's TV series

extension SearchPlanExecutor {

    /// Answers a "by person" TV query from the person's TV credits, since TMDb's
    /// discover/tv cannot filter by person. Credits arrive ranked by relevance
    /// (episode count) from the data source, so that order is preserved.
    ///
    /// - Parameters:
    ///   - plan: The plan to answer.
    ///   - known: The people already found, by name.
    ///   - degradations: Receives a note for each part of the plan that was not met.
    ///
    func executeByPersonTVSeries(
        _ plan: SearchPlan,
        known: [String: PersonListItem],
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let people = try await people(for: plan, known: known, into: &degradations)
        guard !people.isEmpty else {
            return try await executeWithoutPerson(plan, degradations: &degradations)
        }

        var series: [TVSeriesListItem] = []
        for person in people {
            let work = try await dataSource.tvSeriesCredits(forPerson: person.id)
            // What a writer or director made, and what an actor is in. Either
            // stands in for the other when it is all there is.
            let asksForCrew = plan.crewRole != nil || !person.isActor
            let (wanted, other) = asksForCrew ? (work.crew, work.cast) : (work.cast, work.crew)
            series += wanted.isEmpty ? other : wanted
        }

        let bounds = bounds(for: plan)
        series = filterByYear(series, bounds: bounds, date: { $0.firstAirDate })
        let taste = try await taste(for: plan, mediaType: .tv, into: &degradations)
        let attainable = taste.attainable(among: series.map(\.genreIDs))
        let isAsked = try await isTVSeriesAsked(for: plan)
        series = narrowed(series, minRating: taste.minRating, rating: Self.rating, into: &degradations) {
            isAsked($0) && attainable.matches($0.genreIDs) && Self.isFromOrigin(of: plan, $0)
        }
        noteRelaxed(attainable, from: taste, into: &degradations)
        series = applyExclusions(series, plan: plan, name: { $0.name }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            tvSeries: cap(dedupe(series)),
            degradations: degradations
        )
    }

    private static func isFromOrigin(of plan: SearchPlan, _ series: TVSeriesListItem) -> Bool {
        let language = nonBlank(plan.originalLanguage)
        let country = nonBlank(plan.originCountry)
        return (language == nil || series.originalLanguage == language)
            && (country.map(series.originCountries.contains) ?? true)
    }

    func noteRelaxed(_ taste: Taste, from asked: Taste, into degradations: inout [SearchDegradation]) {
        if taste.genreIDs != asked.genreIDs, !degradations.contains(.relaxedConstraints) {
            degradations.append(.relaxedConstraints)
        }
    }

    /// Answers a TV plan whose name is nobody's: every comedy for "low budget comedy
    /// shows", and otherwise what an unresolved name gives.
    private func executeWithoutPerson(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        guard !plan.genres.isEmpty || plan.moodTerm != nil else {
            return try await executeUnresolvedPerson(plan, degradations: &degradations)
        }
        var plan = plan
        plan.intent = .browse
        plan.people = []
        return try await executeDiscover(WeighedNames(plan: plan), degradations: &degradations)
    }

    ///
    /// Answers a plan in which nothing resolved, such as a "by person" plan none
    /// of whose names is a person.
    ///
    /// "Mission Impossible movies" has the shape of "Tom Hanks movies", so the
    /// planner reads a name there. When nobody has it, the titles of that name are
    /// what the prompt was after, and they are a better answer than the popular
    /// list, which is what any other plan with nothing to go on gets.
    ///
    func executeUnresolvedPerson(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let query = (plan.people + plan.crew.map(\.name)).joined(separator: " ")
        guard plan.intent == .byPerson, !query.isEmpty else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }
        guard plan.list == nil else {
            return try await executeListWord(plan, besideTitle: query, degradations: &degradations)
        }

        let titles = try await searchTitles(query, mediaType: plan.mediaType)
        guard !titles.isEmpty else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }
        var names = WeighedNames(plan: plan)
        names.plan.people = []
        names.plan.crew = []
        return try await result(for: titles, names: names, degradations: &degradations)
    }

}
