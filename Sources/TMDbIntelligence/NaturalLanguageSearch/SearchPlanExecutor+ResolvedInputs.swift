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
        /// Those of `genreIDs` that only a mood stands for, beside a genre that the
        /// plan names.
        var moodGenreIDs: [Genre.ID] = []
        /// The genres of the title that the results should be like, any of which will
        /// do. Used only when the plan names no genre.
        var similarGenreIDs: [Genre.ID] = []
        var companyIDs: [Company.ID] = []
        /// The companies of the studio the plan's name stands for, any of which
        /// will do. Unlike `companyIDs` they are what the prompt is about, so they
        /// are never dropped.
        var studioIDs: [Company.ID] = []
        /// The people whose films are those they are in.
        var castIDs: [Person.ID] = []
        /// The people whose films are those they worked on.
        var crewIDs: [Person.ID] = []
        /// The people whose films are those they are in or worked on.
        var castOrCrewIDs: [Person.ID] = []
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

        var personIDs: [Person.ID] {
            castIDs + crewIDs + castOrCrewIDs
        }

        /// The genres to ask discover for, or nil for none.
        var anyGenreIDs: [Genre.ID]? {
            let ids = genreIDs.isEmpty ? similarGenreIDs : genreIDs
            return ids.isEmpty ? nil : ids
        }

        var genresJoin: DiscoverFilterJoin? {
            genreIDs.isEmpty && !similarGenreIDs.isEmpty ? .or : nil
        }

        var hasRuntime: Bool {
            runtimeMin != nil || runtimeMax != nil
        }

        /// Whether the plan says whose titles, or where from, a list word narrows.
        var hasSubject: Bool {
            !studioIDs.isEmpty || !personIDs.isEmpty
                || originalLanguage != nil || originCountry != nil
        }

        /// Whether there is nothing to filter by.
        var isEmpty: Bool {
            genreIDs.isEmpty && companyIDs.isEmpty && studioIDs.isEmpty && personIDs.isEmpty
                && originalLanguage == nil && originCountry == nil && bounds == nil && !hasRuntime
                && minRating == nil
        }

        /// Returns a copy with the named constraints removed (for relaxation).
        func dropping(
            moodGenres: Bool = false,
            companies: Bool = false,
            bounds dropBounds: Bool = false,
            genres: Bool = false,
            runtime: Bool = false,
            rating: Bool = false
        ) -> ResolvedInputs {
            var inputs = self
            if moodGenres {
                inputs.genreIDs.removeAll(where: moodGenreIDs.contains)
                inputs.moodGenreIDs = []
            }
            if companies { inputs.companyIDs = [] }
            if dropBounds {
                inputs.bounds = nil
                inputs.releaseWindow = nil
            }
            if genres {
                inputs.genreIDs = []
                inputs.similarGenreIDs = []
                inputs.moodGenreIDs = []
            }
            if runtime {
                inputs.runtimeMin = nil
                inputs.runtimeMax = nil
            }
            if rating { inputs.minRating = nil }
            return inputs
        }
    }

    /// The genres and minimum rating a plan asks for, with those its mood stands for.
    struct Taste {

        var genreIDs: [Genre.ID]

        /// Those of `genreIDs` that only the mood stands for, beside a genre that the
        /// plan names.
        var moodGenreIDs: [Genre.ID] = []
        var minRating: Double?

        /// Without the genres of the mood when they leave no title of the named ones:
        /// few documentaries are dramas for the family too.
        func attainable(among genreIDsOfTitles: [[Genre.ID]]) -> Taste {
            guard !moodGenreIDs.isEmpty, !genreIDsOfTitles.contains(where: { matches($0) }) else {
                return self
            }
            return Taste(genreIDs: genreIDs.filter { !moodGenreIDs.contains($0) }, minRating: minRating)
        }

        func matches(_ genreIDs: [Genre.ID]) -> Bool {
            self.genreIDs.allSatisfy(genreIDs.contains)
        }

    }

    func taste(
        for plan: SearchPlan,
        mediaType: SearchPlan.MediaType?,
        into degradations: inout [SearchDegradation]
    ) async throws -> Taste {
        let named = try await resolveGenres(plan.genres, mediaType: mediaType, into: &degradations)
        // Films that are not out yet have no votes.
        let isUnrated = isDatedAfterThisYear(plan)
        let minRating = isUnrated ? nil : plan.minRating
        if minRating != plan.minRating {
            degradations.append(.relaxedConstraints)
        }
        guard let term = plan.moodTerm, let mapping = MoodLexicon.mapping(for: term) else {
            return Taste(genreIDs: named, minRating: minRating)
        }
        degradations.append(.moodApproximated(term))
        let mood = try await resolveGenres(mapping.genres, mediaType: mediaType, into: &degradations)
            .filter { !named.contains($0) }
        return Taste(
            genreIDs: named + mood,
            moodGenreIDs: named.isEmpty ? [] : mood,
            minRating: minRating ?? (isUnrated || plan.list == .upcoming ? nil : mapping.minRating)
        )
    }

    func resolveInputs(
        for plan: SearchPlan,
        names: WeighedNames,
        into degradations: inout [SearchDegradation]
    ) async throws -> ResolvedInputs {
        let taste = try await taste(for: plan, mediaType: plan.mediaType, into: &degradations)
        let studioIDs = names.studioIDs
        // A plan that has a studio names no company but the studio itself.
        let companyIDs = studioIDs.isEmpty ? try await resolveCompanies(plan.companies, into: &degradations) : []
        let named = try await namedPeople(in: plan, known: names.people, into: &degradations)

        var inputs = ResolvedInputs(
            genreIDs: taste.genreIDs,
            moodGenreIDs: taste.moodGenreIDs,
            companyIDs: companyIDs,
            studioIDs: studioIDs,
            castIDs: named.cast.map(\.id),
            crewIDs: named.crew.flatMap(\.people).map(\.id),
            castOrCrewIDs: named.castOrCrew.map(\.id),
            originalLanguage: Self.nonBlank(plan.originalLanguage),
            originCountry: Self.nonBlank(plan.originCountry),
            bounds: bounds(for: plan),
            runtimeMin: Self.sanitizedRuntime(plan.runtimeMinMinutes),
            runtimeMax: Self.sanitizedRuntime(plan.runtimeMaxMinutes),
            minRating: Self.sanitizedRating(taste.minRating)
        )
        if plan.mediaType != .tv {
            let films = try await limit(crewFilms(of: named.crew), to: named.castOrCrew)
            if let inJob = films.inJob, !inJob.isEmpty {
                inputs.crewFilms = inJob
                inputs.crewFilmsInAnyJob = films.inAnyJob
            } else {
                inputs.crewFilms = films.inAnyJob
                if films.inJob != nil, films.inAnyJob?.isEmpty == false,
                   !degradations.contains(.relaxedConstraints) {
                    degradations.append(.relaxedConstraints)
                }
            }
        }
        if inputs.hasSubject || plan.intent == .browse || plan.intent == .similar || !taste.genreIDs.isEmpty {
            inputs.releaseWindow = releaseWindow(for: plan)
        }
        return inputs
    }

    ///
    /// Builds progressively relaxed inputs: full, then without the genres of a mood
    /// beside a genre asked for by name, then with fewer votes behind a rating, which
    /// nobody asked for either, then dropping companies, the date window, genres, the
    /// rating floor, the runtime, and finally the job a film-maker is asked for by.
    ///
    /// Only adds a step when it actually drops something, so legitimate
    /// single-constraint queries aren't re-run. The constraints closest to user
    /// intent are relaxed last.
    ///
    static func relaxationLadder(_ inputs: ResolvedInputs) -> [ResolvedInputs] {
        var ladder = [inputs]
        var current = inputs

        if !current.moodGenreIDs.isEmpty {
            current = current.dropping(moodGenres: true)
            ladder.append(current)
        }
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
        if !current.genreIDs.isEmpty || !current.similarGenreIDs.isEmpty {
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
