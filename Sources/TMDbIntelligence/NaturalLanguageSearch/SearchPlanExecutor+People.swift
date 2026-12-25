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
    ///   - list: The list word beside the names. With one, a word that finds only
    ///     somebody obscure is not taken for a name.
    ///   - degradations: Receives a note for each name nobody has.
    ///
    func resolvePeople(
        _ names: [String],
        crewRole: String? = nil,
        mediaType: SearchPlan.MediaType? = nil,
        list: SearchPlan.ListKind? = nil,
        into degradations: inout [SearchDegradation]
    ) async throws -> [PersonListItem] {
        var people: [PersonListItem] = []
        for name in names {
            let found = try await self.people(named: name, crewRole: crewRole, mediaType: mediaType)
            if list != nil, found.people.count == 1, !Self.isKnownPerson(found.people[0], named: name) {
                degradations.append(.unresolvedPerson(name))
                continue
            }
            people += found.people
            degradations += found.missing.map(SearchDegradation.unresolvedPerson)
        }

        return people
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
    /// when it is the whole of somebody's name: "Tom Hanks and meg ryan".
    private func person(
        named name: String,
        amongNames names: [String],
        crewRole: String?
    ) async throws -> PersonListItem? {
        let person = try await person(named: name, crewRole: crewRole)
        let isCapitalised = name.contains(where: \.isUppercase)
        guard !isCapitalised, names.contains(where: { $0.contains(where: \.isUppercase) }) else {
            return person
        }
        return person.flatMap { TitleMatch(title: $0.name, query: name) == .exact ? $0 : nil }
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
        let titles = mediaType == .tv
            ? try await dataSource.searchTVSeries(query: name).map(\.name)
            : try await dataSource.searchMovies(query: name).map(\.title)
        return titles.contains { TitleMatch(title: $0, query: name) != .other }
    }

    /// TMDb's best match for a name. Where several people share that name and the
    /// plan asks about a job, the one known for that kind of work is meant:
    /// "directed by Steve McQueen" is the director, not the actor.
    private func person(named name: String, crewRole: String?) async throws -> PersonListItem? {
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
    func executeByPersonTVSeries(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let people = try await resolvePeople(
            plan.people,
            crewRole: plan.crewRole,
            mediaType: plan.mediaType,
            list: plan.list,
            into: &degradations
        )
        guard !people.isEmpty else {
            return try await executeUnresolvedPerson(plan, degradations: &degradations)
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

        let bounds = plan.date.map(yearBounds(for:))
        series = filterByYear(series, bounds: bounds, date: { $0.firstAirDate })
        series = narrowed(series, for: plan, into: &degradations)
        series = applyExclusions(series, plan: plan, name: { $0.name }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            tvSeries: cap(dedupe(series)),
            degradations: degradations
        )
    }

    /// Applies the rating floor and list word of a plan, each unless it would leave
    /// nothing.
    private func narrowed(
        _ series: [TVSeriesListItem],
        for plan: SearchPlan,
        into degradations: inout [SearchDegradation]
    ) -> [TVSeriesListItem] {
        let window = releaseWindow(for: plan.list)
        let floor = Self.sanitizedRating(plan.minRating)
        let released = series.filter { window?.contains($0.firstAirDate) ?? true }
        let candidates = released.isEmpty ? series : released
        let rated = candidates.filter { ($0.voteAverage ?? 0) >= floor ?? 0 }
        if !series.isEmpty, released.isEmpty || rated.isEmpty {
            degradations.append(.relaxedConstraints)
        }
        return rated.isEmpty ? candidates : rated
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
        let query = plan.people.joined(separator: " ")
        // "popular movies with subtitles" is after popular movies, not that title.
        let mayBeTitle = plan.list == nil || query.contains(where: \.isUppercase)
        guard plan.intent == .byPerson, !query.isEmpty, mayBeTitle else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }

        if plan.mediaType == .tv {
            let series = try await dataSource.searchTVSeries(query: query)
            guard !series.isEmpty else {
                return try await executeUnderspecified(plan, degradations: &degradations)
            }
            return NaturalLanguageSearchResult(
                interpretation: plan.interpretationText,
                tvSeries: cap(dedupe(series)),
                degradations: degradations
            )
        }

        let movies = try await dataSource.searchMovies(query: query)
        guard !movies.isEmpty else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            degradations: degradations
        )
    }

}
