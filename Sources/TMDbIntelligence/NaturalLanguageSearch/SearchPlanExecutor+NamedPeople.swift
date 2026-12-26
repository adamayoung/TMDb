//
//  SearchPlanExecutor+NamedPeople.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The people a plan names, by what a film of theirs is.
///
struct NamedPeople {

    /// Those whose films are the ones they are in.
    var cast: [PersonListItem] = []

    /// Those whose films are the ones they worked on, by the job they are named for.
    var crew: [FilmMakers] = []

    /// Those whose films are both.
    var castOrCrew: [PersonListItem] = []

}

extension SearchPlanExecutor {

    /// Finds the people a plan names, and sorts them by what the plan asks of each.
    func namedPeople(
        in plan: SearchPlan,
        known: [String: PersonListItem],
        into degradations: inout [SearchDegradation]
    ) async throws -> NamedPeople {
        let people = try await people(for: plan, known: known, into: &degradations)
        let credited = try await filmMakers(creditedIn: plan, into: &degradations)

        // A crew role asks for what they made. Without one, a person's films are
        // those they are known for: an actor's roles, anyone else's work.
        guard plan.crewRole == nil else {
            let group = FilmMakers(people: people, role: plan.crewRole, isRoleImplied: plan.isCrewRoleImplied)
            return NamedPeople(crew: [group] + credited)
        }
        guard !credited.isEmpty else {
            let crew = FilmMakers(people: people.filter { !$0.isActor }, role: nil, isRoleImplied: false)
            return NamedPeople(cast: people.filter(\.isActor), crew: [crew])
        }

        // "Movies with John Huston directed by Roman Polanski" has the job, so Huston
        // can be in the film although he is known for directing. Somebody named twice
        // has to be: "movies with Woody Allen directed by Woody Allen".
        let creditedIDs = Set(credited.flatMap(\.people).map(\.id))
        let isInCast = { (person: PersonListItem) in person.isActor || creditedIDs.contains(person.id) }
        return NamedPeople(
            cast: people.filter(isInCast),
            crew: credited,
            castOrCrew: people.filter { !isInCast($0) }
        )
    }

    /// Leaves out the films that only thank somebody who counts for being in a film or
    /// working on it, which discover matches too.
    func limit(
        _ films: (inJob: CrewFilms?, inAnyJob: CrewFilms?),
        to people: [PersonListItem]
    ) async throws -> (inJob: CrewFilms?, inAnyJob: CrewFilms?) {
        var films = films
        for person in people {
            async let cast = dataSource.movieIDs(withCastMember: person.id)
            async let crew = dataSource.movieCrewCredits(forPerson: person.id)
            let theirs = try await cast.union(crew.filter(\.isWork).map(\.id))
            films.inJob = films.inJob?.limited(to: theirs)
            films.inAnyJob = films.inAnyJob?.limited(to: theirs)
        }
        return films
    }

    /// The people in a plan's `crew`, with those of one job together.
    private func filmMakers(
        creditedIn plan: SearchPlan,
        into degradations: inout [SearchDegradation]
    ) async throws -> [FilmMakers] {
        var groups: [FilmMakers] = []
        for credit in plan.crew {
            let people = try await resolvePeople(
                [credit.name],
                crewRole: credit.role,
                mediaType: plan.mediaType,
                mustBeKnown: plan.list != nil || credit.isRoleImplied,
                into: &degradations
            )
            guard !people.isEmpty else {
                continue
            }
            let isSameJob = { (group: FilmMakers) in
                group.role?.caseInsensitiveCompare(credit.role) == .orderedSame
                    && group.isRoleImplied == credit.isRoleImplied
            }
            if let index = groups.firstIndex(where: isSameJob) {
                groups[index].people += people
            } else {
                groups.append(FilmMakers(people: people, role: credit.role, isRoleImplied: credit.isRoleImplied))
            }
        }
        return groups
    }

}
