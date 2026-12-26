//
//  SearchPlanExecutor+Helpers.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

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
        for name in names.flatMap(GenreLexicon.names) {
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
        let companies = inputs.studioIDs.isEmpty ? inputs.companyIDs : inputs.studioIDs
        return DiscoverMovieFilter(
            people: inputs.castOrCrewIDs.isEmpty ? nil : inputs.castOrCrewIDs,
            originalLanguage: inputs.originalLanguage,
            genres: inputs.anyGenreIDs,
            primaryReleaseYear: inputs.bounds.map(primaryReleaseYear(for:))
                ?? inputs.releaseWindow.map(primaryReleaseYear(touching:)),
            voteAverageMin: Self.sanitizedRating(inputs.minRating),
            voteCountMin: inputs.minRating.map { _ in inputs.ratedVoteCount },
            companies: companies.isEmpty ? nil : companies,
            runtimeMin: Self.runtimeFloor(for: inputs),
            runtimeMax: inputs.runtimeMax.map { RuntimeMinutes.duration(fromMinutes: $0) },
            includeAdult: false,
            withCast: inputs.castIDs.isEmpty ? nil : inputs.castIDs,
            withCrew: inputs.crewIDs.isEmpty ? nil : inputs.crewIDs,
            withOriginCountry: inputs.originCountry,
            // A year holds more French films than fit on a page, so the films outside the
            // window would leave none of those in it. This also counts a film that is
            // released again, which the caller drops.
            releaseDateMin: inputs.releaseWindow?.start,
            releaseDateMax: inputs.releaseWindow?.end,
            genresJoin: inputs.genresJoin,
            companiesJoin: inputs.studioIDs.isEmpty ? nil : .or
        )
    }

    func tvFilter(plan: SearchPlan, inputs: ResolvedInputs) -> DiscoverTVSeriesFilter {
        var firstAirDateYear: Int?
        var firstAirDateMin: Date?
        var firstAirDateMax: Date?
        let upcomingStart = plan.list == .upcoming ? inputs.releaseWindow?.start : nil
        if let bounds = inputs.bounds, let upcomingStart {
            // "upcoming British tv shows this year" asks for the rest of the year.
            firstAirDateMin = startOfYear(bounds.from).map { max($0, upcomingStart) }
            firstAirDateMax = endOfYear(bounds.to)
        } else if let bounds = inputs.bounds {
            if bounds.from == bounds.to {
                firstAirDateYear = bounds.from
            } else {
                firstAirDateMin = startOfYear(bounds.from)
                firstAirDateMax = endOfYear(bounds.to)
            }
        } else {
            firstAirDateMin = upcomingStart
        }
        let episodes = inputs.releaseWindow == nil ? nil : episodeDates(for: plan)

        let companies = inputs.studioIDs.isEmpty ? inputs.companyIDs : inputs.studioIDs
        return DiscoverTVSeriesFilter(
            originalLanguage: inputs.originalLanguage,
            genres: inputs.anyGenreIDs,
            firstAirDateYear: firstAirDateYear,
            firstAirDateMin: firstAirDateMin,
            firstAirDateMax: firstAirDateMax,
            airDateMin: episodes?.first,
            airDateMax: episodes?.last,
            voteAverageMin: Self.sanitizedRating(inputs.minRating),
            voteCountMin: inputs.minRating.map { _ in inputs.ratedVoteCount },
            companies: companies.isEmpty ? nil : companies,
            runtimeMin: Self.runtimeFloor(for: inputs),
            runtimeMax: inputs.runtimeMax.map { RuntimeMinutes.duration(fromMinutes: $0) },
            includeAdult: false,
            withOriginCountry: inputs.originCountry,
            withPeople: inputs.personIDs.isEmpty ? nil : inputs.personIDs,
            genresJoin: inputs.genresJoin,
            companiesJoin: inputs.studioIDs.isEmpty ? nil : .or
        )
    }

    /// The days a series on now has an episode on. TMDb's own list of series on the
    /// air covers a week.
    func episodeDates(for plan: SearchPlan) -> (first: Date, last: Date)? {
        guard plan.list == .airingToday || plan.list == .nowPlaying,
              let today = day(fromToday: 0),
              let last = plan.list == .airingToday ? today : day(fromToday: 6)
        else {
            return nil
        }
        return (today, last)
    }

    /// Drops a nonsensical runtime the model sometimes invents (e.g. 0).
    static func sanitizedRuntime(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }

    /// Drops a blank value, which is not a filter.
    static func nonBlank(_ value: String?) -> String? {
        guard let value, !value.allSatisfy(\.isWhitespace) else {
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
        case .yearsFromNow(let start, let end):
            let last = end.map { current + $0 } ?? Self.furthestYear
            let first = start.map { current + $0 } ?? min(last, Self.firstFilmYear)
            return (min(first, last), max(first, last))
        }
    }

    /// TMDb's oldest film is from this year: the floor for a date with no lower bound.
    private static let firstFilmYear = 1874

    /// The last year a four-digit date can hold: the ceiling for a date with no upper bound.
    private static let furthestYear = 9999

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

    /// Whether a plan's date has more years in it than its prompt asks for.
    static func isDateWidened(in plan: SearchPlan, prompt: String?) -> Bool {
        plan.date != nil && prompt.map { RelativeDateParser.widensRange(SearchPlanLexicon.normalize($0)) } == true
    }

    /// Whether a plan's date begins after the current year, so that hardly anything it
    /// covers is out or has votes.
    func isDatedAfterThisYear(_ plan: SearchPlan) -> Bool {
        plan.date.map { yearBounds(for: $0).from > currentYear() } ?? false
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

        return items.filter { isReleased(date($0), within: bounds) }
    }

    /// Whether a release date is within a range of years. One TMDb does not know is not.
    func isReleased(_ date: Date?, within bounds: (from: Int, to: Int)) -> Bool {
        date.map { (bounds.from ... bounds.to).contains(year(of: $0)) } ?? false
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

extension [SearchDegradation] {

    /// Notes, once, that something the prompt asks for was left out or widened.
    mutating func noteRelaxed() {
        if !contains(.relaxedConstraints) {
            append(.relaxedConstraints)
        }
    }

}
