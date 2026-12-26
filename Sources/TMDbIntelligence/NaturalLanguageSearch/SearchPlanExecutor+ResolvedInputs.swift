//
//  SearchPlanExecutor+ResolvedInputs.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension SearchPlanExecutor {

    struct ResolvedInputs {
        var genreIDs: [Genre.ID] = []
        var companyIDs: [Company.ID] = []
        /// The companies of the studio the plan's name stands for, any of which
        /// will do. Unlike `companyIDs` they are what the prompt is about, so they
        /// are never dropped.
        var studioIDs: [Company.ID] = []
        /// The people whose films are those they are in.
        var castIDs: [Person.ID] = []
        /// The people whose films are those they worked on.
        var crewIDs: [Person.ID] = []
        /// Which films of the people in `crewIDs` count.
        var crewFilms: CrewFilms?
        /// What stands in for `crewFilms` when none of those can be found. Nil when
        /// they are not narrowed to a job.
        var crewFilmsInAnyJob: CrewFilms?
        var originalLanguage: String?
        var originCountry: String?
        var bounds: (from: Int, to: Int)?
        /// The release dates a list word beside a name, nationality or filter asks for.
        var releaseWindow: ReleaseWindow?
        var runtimeMin: Int?
        var runtimeMax: Int?
        var minRating: Double?
        /// How many votes a title needs for `minRating` to be compared with its rating.
        var ratedVoteCount = SearchPlanExecutor.ratedVoteCount

        var hasRuntime: Bool {
            runtimeMin != nil || runtimeMax != nil
        }

        /// Whether the plan says whose titles, or where from, a list word narrows.
        var hasSubject: Bool {
            !studioIDs.isEmpty || !castIDs.isEmpty || !crewIDs.isEmpty
                || originalLanguage != nil || originCountry != nil
        }

        /// Whether there is nothing to filter by.
        var isEmpty: Bool {
            genreIDs.isEmpty && companyIDs.isEmpty && studioIDs.isEmpty && castIDs.isEmpty && crewIDs.isEmpty
                && originalLanguage == nil && originCountry == nil && bounds == nil && !hasRuntime
                && minRating == nil
        }

        /// Returns a copy with the named constraints removed (for relaxation).
        func dropping(
            companies: Bool = false,
            bounds dropBounds: Bool = false,
            genres: Bool = false,
            runtime: Bool = false,
            rating: Bool = false
        ) -> ResolvedInputs {
            var inputs = self
            if companies { inputs.companyIDs = [] }
            if dropBounds {
                inputs.bounds = nil
                inputs.releaseWindow = nil
            }
            if genres { inputs.genreIDs = [] }
            if runtime {
                inputs.runtimeMin = nil
                inputs.runtimeMax = nil
            }
            if rating { inputs.minRating = nil }
            return inputs
        }
    }

    func resolveInputs(
        for plan: SearchPlan,
        reading: NameReading?,
        into degradations: inout [SearchDegradation]
    ) async throws -> ResolvedInputs {
        var genreNames = plan.genres
        var minRating = plan.minRating
        if let term = plan.moodTerm, let mapping = MoodLexicon.mapping(for: term) {
            genreNames += mapping.genres
            minRating = minRating ?? mapping.minRating
            degradations.append(.moodApproximated(term))
        }

        let genreIDs = try await resolveGenres(
            genreNames,
            mediaType: plan.mediaType,
            into: &degradations
        )
        let studioIDs = reading?.studioIDs ?? []
        // A plan that has a studio names no company but the studio itself.
        let companyIDs = studioIDs.isEmpty ? try await resolveCompanies(plan.companies, into: &degradations) : []
        let people = studioIDs.isEmpty
            ? try await people(for: plan, known: reading?.person, into: &degradations)
            : []
        // A crew role asks for what they made. Without one, a person's films are
        // those they are known for: an actor's roles, anyone else's work.
        let cast = plan.crewRole == nil ? people.filter(\.isActor) : []
        let crew = plan.crewRole == nil ? people.filter { !$0.isActor } : people

        var inputs = ResolvedInputs(
            genreIDs: genreIDs,
            companyIDs: companyIDs,
            studioIDs: studioIDs,
            castIDs: cast.map(\.id),
            crewIDs: crew.map(\.id),
            originalLanguage: Self.nonBlank(plan.originalLanguage),
            originCountry: Self.nonBlank(plan.originCountry),
            bounds: bounds(for: plan),
            runtimeMin: Self.sanitizedRuntime(plan.runtimeMinMinutes),
            runtimeMax: Self.sanitizedRuntime(plan.runtimeMaxMinutes),
            minRating: Self.sanitizedRating(minRating)
        )
        if plan.mediaType != .tv {
            let films = try await crewFilms(of: crew, for: plan)
            if let inJob = films.inJob, !inJob.isEmpty {
                inputs.crewFilms = inJob
                inputs.crewFilmsInAnyJob = films.inAnyJob
            } else {
                inputs.crewFilms = films.inAnyJob
                if films.inJob != nil, films.inAnyJob?.isEmpty == false {
                    degradations.append(.relaxedConstraints)
                }
            }
        }
        if inputs.hasSubject || plan.intent == .browse {
            inputs.releaseWindow = releaseWindow(for: plan)
        }
        return inputs
    }

    ///
    /// Builds progressively relaxed inputs: full, then with fewer votes behind a
    /// rating, which nobody asked for by name, then dropping companies, the date
    /// window, genres, the rating floor, the runtime, and finally the job a
    /// film-maker is asked for by.
    ///
    /// Only adds a step when it actually drops something, so legitimate
    /// single-constraint queries aren't re-run. The constraints closest to user
    /// intent are relaxed last.
    ///
    static func relaxationLadder(_ inputs: ResolvedInputs) -> [ResolvedInputs] {
        var ladder = [inputs]
        var current = inputs

        if current.minRating != nil {
            current.ratedVoteCount = fewestRatedVotes
            ladder.append(current)
        }
        if !current.companyIDs.isEmpty {
            current = current.dropping(companies: true)
            ladder.append(current)
        }
        if current.bounds != nil || current.releaseWindow != nil {
            current = current.dropping(bounds: true)
            ladder.append(current)
        }
        if !current.genreIDs.isEmpty {
            current = current.dropping(genres: true)
            ladder.append(current)
        }
        if current.minRating != nil {
            current = current.dropping(rating: true)
            ladder.append(current)
        }
        if current.hasRuntime {
            current = current.dropping(runtime: true)
            ladder.append(current)
        }
        if current.crewFilmsInAnyJob != nil {
            current.crewFilms = current.crewFilmsInAnyJob
            current.crewFilmsInAnyJob = nil
            ladder.append(current)
        }

        return ladder
    }

}
