//
//  SearchPlanExecutor+Lists.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

// MARK: - Lists

extension SearchPlanExecutor {

    func executeList(_ plan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        var degradations: [SearchDegradation] = []
        guard let kind = plan.list else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }

        // "Popular Mechanics" is a title and "what's popular on Netflix" is not.
        // Only TMDb can tell, so the planner passes such a prompt on as a title.
        if let title = plan.title, !title.isEmpty {
            if let found = try await titles(named: title) {
                return found
            }
            degradations.append(.underspecified)
        }
        return try await curatedList(kind, mediaType: plan.mediaType, degradations: degradations)
    }

    func executeUnderspecified(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        degradations.append(.underspecified)
        return try await curatedList(
            plan.list ?? .popular,
            mediaType: plan.mediaType == .tv ? .tv : .movie,
            interpretation: plan.interpretationText,
            degradations: degradations
        )
    }

    /// What a title search finds, when it finds something of exactly that name.
    private func titles(named title: String) async throws -> NaturalLanguageSearchResult? {
        let found = try await dataSource.searchAll(query: title)
        let names = found.movies.flatMap { [$0.title, $0.originalTitle] }
            + found.tvSeries.flatMap { [$0.name, $0.originalName] }
        guard names.contains(where: { TitleMatch(title: $0, query: title).isExact }) else {
            return nil
        }
        return NaturalLanguageSearchResult(
            interpretation: title,
            movies: cap(found.movies),
            tvSeries: cap(found.tvSeries),
            people: cap(found.people)
        )
    }

    private func curatedList(
        _ kind: SearchPlan.ListKind,
        mediaType: SearchPlan.MediaType?,
        interpretation: String? = nil,
        degradations: [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        var movies: [MovieListItem] = []
        var tvSeries: [TVSeriesListItem] = []
        var people: [PersonListItem] = []
        switch mediaType {
        case .person:
            // TMDb keeps two lists of people. Every other kind is about now.
            people = kind == .popular || kind == .topRated
                ? try await dataSource.popularPeople()
                : try await dataSource.trendingPeople(inTimeWindow: kind == .trendingThisWeek ? .week : .day)

        case .tv where kind == .upcoming:
            // TMDb has no such list for TV. Its nearest, "on the air", is of series
            // that are already running.
            tvSeries = try await dataSource.discoverTVSeries(
                filter: DiscoverTVSeriesFilter(firstAirDateMin: date(daysFromToday: 1), includeAdult: false),
                sortedBy: nil
            )

        case .tv:
            tvSeries = try await dataSource.curatedTVSeries(kind)

        case .movie, .none:
            movies = try await dataSource.curatedMovies(kind)
        }

        return NaturalLanguageSearchResult(
            interpretation: interpretation,
            movies: cap(movies),
            tvSeries: cap(tvSeries),
            people: cap(people),
            degradations: degradations
        )
    }

}

// MARK: - List words beside a person

extension SearchPlanExecutor {

    /// The release dates a list word asks for: "upcoming Tom Hanks movies".
    struct ReleaseWindow: Equatable {

        let start: Date
        let end: Date?

        func contains(_ date: Date?) -> Bool {
            guard let date else {
                return false
            }
            return date >= start && end.map { date <= $0 } ?? true
        }

    }

    /// Roughly how long a film is in cinemas. TMDb's own now-playing list reaches
    /// back about six weeks.
    private static let daysInCinemas = 45

    /// Popular and trending need no window, because discover already sorts by
    /// popularity.
    func releaseWindow(for list: SearchPlan.ListKind?) -> ReleaseWindow? {
        switch list?.kind {
        case .upcoming:
            date(daysFromToday: 1).map { ReleaseWindow(start: $0, end: nil) }

        case .nowPlaying:
            date(daysFromToday: -Self.daysInCinemas).map { ReleaseWindow(start: $0, end: date(daysFromToday: 0)) }

        case .trending, .trendingThisWeek, .popular, .topRated, .airingToday, .none:
            nil
        }
    }

    /// The years a window touches. Discover filters a movie's own release date by
    /// year only, so the caller drops the rest by date.
    func primaryReleaseYear(touching window: ReleaseWindow) -> DiscoverMovieFilter.PrimaryReleaseYearFilter {
        let first = year(of: window.start)
        return window.end.map { primaryReleaseYear(for: (from: first, to: year(of: $0))) } ?? .from(first)
    }

    /// A day-precision date counted from the day on the user's own calendar, for
    /// the same reason as ``currentYear()``.
    func date(daysFromToday days: Int) -> Date? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = .current
        let today = local.dateComponents([.year, .month, .day], from: now())
        return calendar().date(from: today).flatMap { calendar().date(byAdding: .day, value: days, to: $0) }
    }

    /// Whether the person found for a name beside a list word is who was meant.
    ///
    /// TMDb has a person for nearly any word, and here there is the list to fall
    /// back on, so "popular movies by genre" must not become the films of Arthur
    /// Genre. Popularity separates the two by a wide margin: the people "genre",
    /// "dogs" and "friends" find have less than 0.3, and those "denzel" and
    /// "tarantino" find have more than 6.
    static func isKnownPerson(_ person: PersonListItem, named name: String) -> Bool {
        (person.popularity ?? 0) >= 1
            || (name.contains(" ") && TitleMatch(title: person.name, query: name) == .exact)
    }

}
