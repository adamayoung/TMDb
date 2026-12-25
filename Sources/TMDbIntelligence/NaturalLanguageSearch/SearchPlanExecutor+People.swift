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
    ///   - degradations: Receives a note for each name nobody has.
    ///
    func resolvePeople(
        _ names: [String],
        crewRole: String? = nil,
        into degradations: inout [SearchDegradation]
    ) async throws -> [PersonListItem] {
        var people: [PersonListItem] = []
        for name in names {
            if let person = try await person(named: name, crewRole: crewRole) {
                people.append(person)
                continue
            }

            // "Tom Hanks and Meg Ryan" is two names, but only once nobody turns out
            // to have the whole of it as theirs.
            let parts = Self.splittingNames(name)
            guard parts.count > 1 else {
                degradations.append(.unresolvedPerson(name))
                continue
            }
            for part in parts {
                if let person = try await person(named: part, crewRole: crewRole) {
                    people.append(person)
                } else {
                    degradations.append(.unresolvedPerson(part))
                }
            }
        }

        return people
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
        let people = try await resolvePeople(plan.people, crewRole: plan.crewRole, into: &degradations)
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
        series = applyExclusions(series, plan: plan, name: { $0.name }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            tvSeries: cap(dedupe(series)),
            degradations: degradations
        )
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
        guard plan.intent == .byPerson, !query.isEmpty else {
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
