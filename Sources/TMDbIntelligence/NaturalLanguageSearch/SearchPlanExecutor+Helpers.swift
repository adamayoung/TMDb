//
//  SearchPlanExecutor+Helpers.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

// MARK: - Resolved inputs

extension SearchPlanExecutor {

    struct ResolvedInputs {
        let genreIDs: [Genre.ID]
        let companyIDs: [Company.ID]
        /// The people whose films are those they are in.
        let castIDs: [Person.ID]
        /// The people whose films are those they worked on.
        let crewIDs: [Person.ID]
        let bounds: (from: Int, to: Int)?
        /// The release dates a list word beside a person or a filter asks for.
        var releaseWindow: ReleaseWindow?
        var runtimeMin: Int?
        let runtimeMax: Int?
        let minRating: Double?
        /// How many votes a title needs for `minRating` to be compared with its rating.
        var ratedVoteCount = SearchPlanExecutor.ratedVoteCount

        var hasRuntime: Bool {
            runtimeMin != nil || runtimeMax != nil
        }

        /// Returns a copy with the named constraints removed (for relaxation).
        func dropping(
            companies: Bool = false,
            bounds dropBounds: Bool = false,
            genres: Bool = false,
            runtime: Bool = false,
            rating: Bool = false
        ) -> ResolvedInputs {
            ResolvedInputs(
                genreIDs: genres ? [] : genreIDs,
                companyIDs: companies ? [] : companyIDs,
                castIDs: castIDs,
                crewIDs: crewIDs,
                bounds: dropBounds ? nil : bounds,
                releaseWindow: dropBounds ? nil : releaseWindow,
                runtimeMin: runtime ? nil : runtimeMin,
                runtimeMax: runtime ? nil : runtimeMax,
                minRating: rating ? nil : minRating,
                ratedVoteCount: ratedVoteCount
            )
        }
    }

    func resolveInputs(
        for plan: SearchPlan,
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
        let companyIDs = try await resolveCompanies(plan.companies, into: &degradations)
        let people = try await resolvePeople(
            plan.people,
            crewRole: plan.crewRole,
            mediaType: plan.mediaType,
            list: plan.list,
            into: &degradations
        )
        // A crew role asks for what they made. Without one, a person's films are
        // those they are known for: an actor's roles, anyone else's work.
        let cast = plan.crewRole == nil ? people.filter(\.isActor) : []
        let crew = plan.crewRole == nil ? people.filter { !$0.isActor } : people

        return ResolvedInputs(
            genreIDs: genreIDs,
            companyIDs: companyIDs,
            castIDs: cast.map(\.id),
            crewIDs: crew.map(\.id),
            bounds: bounds(for: plan),
            releaseWindow: people.isEmpty && plan.intent != .browse ? nil : releaseWindow(for: plan),
            runtimeMin: Self.sanitizedRuntime(plan.runtimeMinMinutes),
            runtimeMax: Self.sanitizedRuntime(plan.runtimeMaxMinutes),
            minRating: Self.sanitizedRating(minRating)
        )
    }

}

// MARK: - Resolution

extension SearchPlanExecutor {

    func resolveGenres(
        _ names: [String],
        mediaType: SearchPlan.MediaType?,
        into degradations: inout [SearchDegradation]
    ) async throws -> [Genre.ID] {
        guard !names.isEmpty else {
            return []
        }

        var ids: [Genre.ID] = []
        var unmatchedNames: [String] = []
        for name in names {
            if let id = GenreLexicon.genreID(for: name, mediaType: mediaType) {
                ids.append(id)
            } else {
                unmatchedNames.append(name)
            }
        }

        // Anything the lexicon doesn't know may still be a genre name in the
        // client's language, so match it against the list TMDb returns.
        if !unmatchedNames.isEmpty {
            let genres = mediaType == .tv
                ? try await dataSource.tvSeriesGenres()
                : try await dataSource.movieGenres()

            for name in unmatchedNames {
                let match = genres.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                if let match {
                    ids.append(match.id)
                } else {
                    degradations.append(.unresolvedGenre(name))
                }
            }
        }

        // Several names can share a TV genre ("Action", "Adventure").
        var seen = Set<Genre.ID>()
        return ids.filter { seen.insert($0).inserted }
    }

    func resolveCompanies(
        _ names: [String],
        into degradations: inout [SearchDegradation]
    ) async throws -> [Company.ID] {
        var ids: [Company.ID] = []
        for name in names {
            if let match = try await dataSource.searchCompanies(query: name).first {
                ids.append(match.id)
            } else {
                degradations.append(.unresolvedCompany(name))
            }
        }

        return ids
    }

}

// MARK: - Filter building

extension SearchPlanExecutor {

    func movieFilter(plan: SearchPlan, inputs: ResolvedInputs) -> DiscoverMovieFilter {
        DiscoverMovieFilter(
            genres: inputs.genreIDs.isEmpty ? nil : inputs.genreIDs,
            primaryReleaseYear: inputs.bounds.map(primaryReleaseYear(for:))
                ?? inputs.releaseWindow.map(primaryReleaseYear(touching:)),
            voteAverageMin: Self.sanitizedRating(inputs.minRating),
            voteCountMin: inputs.minRating.map { _ in inputs.ratedVoteCount },
            companies: inputs.companyIDs.isEmpty ? nil : inputs.companyIDs,
            runtimeMin: Self.runtimeFloor(for: inputs),
            runtimeMax: inputs.runtimeMax.map { RuntimeMinutes.duration(fromMinutes: $0) },
            includeAdult: false,
            withCast: inputs.castIDs.isEmpty ? nil : inputs.castIDs,
            withCrew: inputs.crewIDs.isEmpty ? nil : inputs.crewIDs
        )
    }

    func tvFilter(plan: SearchPlan, inputs: ResolvedInputs) -> DiscoverTVSeriesFilter {
        var firstAirDateYear: Int?
        var firstAirDateMin: Date?
        var firstAirDateMax: Date?
        if let bounds = inputs.bounds {
            if bounds.from == bounds.to {
                firstAirDateYear = bounds.from
            } else {
                firstAirDateMin = startOfYear(bounds.from)
                firstAirDateMax = endOfYear(bounds.to)
            }
        }

        return DiscoverTVSeriesFilter(
            genres: inputs.genreIDs.isEmpty ? nil : inputs.genreIDs,
            firstAirDateYear: firstAirDateYear,
            firstAirDateMin: firstAirDateMin,
            firstAirDateMax: firstAirDateMax,
            voteAverageMin: Self.sanitizedRating(inputs.minRating),
            voteCountMin: inputs.minRating.map { _ in inputs.ratedVoteCount },
            companies: inputs.companyIDs.isEmpty ? nil : inputs.companyIDs,
            runtimeMin: Self.runtimeFloor(for: inputs),
            runtimeMax: inputs.runtimeMax.map { RuntimeMinutes.duration(fromMinutes: $0) },
            includeAdult: false,
            withPeople: inputs.castIDs.isEmpty && inputs.crewIDs.isEmpty ? nil : inputs.castIDs + inputs.crewIDs
        )
    }

    /// Drops a nonsensical runtime the model sometimes invents (e.g. 0).
    static func sanitizedRuntime(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }

    /// Drops an out-of-range rating the model sometimes invents (e.g. 0).
    static func sanitizedRating(_ value: Double?) -> Double? {
        guard let value, value > 0, value <= 10 else {
            return nil
        }
        return value
    }

    func primaryReleaseYear(
        for bounds: (from: Int, to: Int)
    ) -> DiscoverMovieFilter.PrimaryReleaseYearFilter {
        bounds.from == bounds.to
            ? .on(bounds.from)
            : .between(start: bounds.from, end: bounds.to)
    }

}

// MARK: - Date helpers

extension SearchPlanExecutor {

    func yearBounds(for date: SearchPlan.RelativeDate) -> (from: Int, to: Int) {
        let current = currentYear()
        switch date {
        case .thisYear:
            return (current, current)
        case .lastYear:
            return (current - 1, current - 1)
        case .recent:
            return (current - 1, current)
        case .lastNYears(let years):
            return (current - max(0, years), current)
        case .decade(let start):
            return (start, start + 9)
        case .exactYear(let year):
            return (year, year)
        case .between(let start, let end):
            return (min(start, end), max(start, end))
        case .since(let year):
            return (year, max(year, current))
        case .upTo(let year):
            return (min(year, Self.firstFilmYear), year)
        }
    }

    /// TMDb's oldest film is from this year: the floor for a date with no lower bound.
    private static let firstFilmYear = 1874

    /// "What year is it?" — a question about the *user's* wall clock, not about
    /// TMDb's data, so it is answered in the local zone. Someone in Los Angeles
    /// saying "this year" at 18:00 on 31 December means the year they can see
    /// on their own calendar.
    ///
    /// This deliberately does **not** use ``calendar()``. Pinning it to GMT
    /// alongside the instant maths would roll "this year" forward eight hours
    /// early for every negative-offset user, and would disagree with
    /// `FoundationModelsSearchPlanGenerator`, which seeds the model's notion of
    /// the current year from the ambient calendar.
    private func currentYear() -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.component(.year, from: now())
    }

    func startOfYear(_ year: Int) -> Date? {
        calendar().date(from: DateComponents(year: year, month: 1, day: 1))
    }

    func endOfYear(_ year: Int) -> Date? {
        calendar().date(from: DateComponents(year: year, month: 12, day: 31))
    }

    func year(of date: Date) -> Int {
        calendar().component(.year, from: date)
    }

    /// GMT, matching both halves of the day-precision date contract: the
    /// instants this builds are formatted into `yyyy-MM-dd` discover query
    /// parameters by `DateFormatter.theMovieDatabase`, and the dates it reads a
    /// year out of were decoded at GMT midnight by
    /// `JSONDecoder.theMovieDatabase`.
    ///
    /// This was the local zone, to match a formatter that had no explicit zone
    /// at all. Both are now GMT, so a year boundary round-trips exactly instead
    /// of shifting a day.
    func calendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

}

// MARK: - Shaping helpers

extension SearchPlanExecutor {

    func filterByYear<Element>(
        _ items: [Element],
        bounds: (from: Int, to: Int)?,
        date: (Element) -> Date?
    ) -> [Element] {
        guard let bounds else {
            return items
        }

        return items.filter { element in
            guard let elementDate = date(element) else {
                return false
            }

            let elementYear = year(of: elementDate)
            return elementYear >= bounds.from && elementYear <= bounds.to
        }
    }

    func applyExclusions<Element>(
        _ items: [Element],
        plan: SearchPlan,
        name: (Element) -> String,
        into degradations: inout [SearchDegradation]
    ) -> [Element] {
        guard !plan.excludeTitles.isEmpty else {
            return items
        }

        let banned = plan.excludeTitles.map { $0.lowercased() }
        let filtered = items.filter { element in
            let lowered = name(element).lowercased()
            return !banned.contains { lowered.contains($0) }
        }
        if filtered.count != items.count {
            degradations.append(.excludedTermsApplied(plan.excludeTitles))
        }
        return filtered
    }

    func dedupe<Element: Identifiable>(_ items: [Element]) -> [Element] {
        var seen = Set<Element.ID>()
        var result: [Element] = []
        for item in items where seen.insert(item.id).inserted {
            result.append(item)
        }

        return result
    }

    func cap<Element>(_ items: [Element]) -> [Element] {
        Array(items.prefix(resultLimit))
    }

    func person(from cast: CastMember) -> PersonListItem {
        PersonListItem(
            id: cast.id,
            name: cast.name,
            originalName: cast.originalName ?? cast.name,
            knownForDepartment: cast.knownForDepartment,
            gender: cast.gender,
            profilePath: cast.profilePath,
            popularity: cast.popularity,
            isAdultOnly: cast.isAdultOnly
        )
    }

    func person(from crew: CrewMember) -> PersonListItem {
        PersonListItem(
            id: crew.id,
            name: crew.name,
            originalName: crew.originalName ?? crew.name,
            knownForDepartment: crew.knownForDepartment,
            gender: crew.gender,
            profilePath: crew.profilePath,
            popularity: crew.popularity,
            isAdultOnly: crew.isAdultOnly
        )
    }

}
