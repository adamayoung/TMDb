//
//  SearchPlanExecutor+Lists.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

private extension SearchPlan {

    /// Whether the plan asks for more than TMDb's lists can do, which take no filter.
    var isFilteredList: Bool {
        guard intent == .list, mediaType != .person, title == nil else {
            return false
        }
        // Upcoming series come from discover already.
        let hasDate = date != nil && !(mediaType == .tv && list == .upcoming)
        // The top rated list has a high rating by itself.
        let hasRating = minRating != nil && list != .topRated
        return hasDate || hasRating || !genres.isEmpty || moodTerm != nil || originalLanguage != nil
            || originCountry != nil || runtimeMinMinutes != nil || runtimeMaxMinutes != nil
    }

}

extension SearchPlan {

    /// The plan as one for a search with filters, when it is a list with some. The
    /// on-device model makes such a plan for "best movies of the 80s".
    func answeringFilteredList() -> SearchPlan {
        guard isFilteredList else {
            return self
        }
        var plan = self
        plan.intent = moodTerm == nil ? .browse : .mood
        if list == .topRated {
            plan.minRating = minRating ?? 7
        }
        return plan
    }

}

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
        return try await curatedList(kind, mediaType: plan.mediaType, date: plan.date, degradations: degradations)
    }

    func executeUnderspecified(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        degradations.append(.underspecified)
        return try await curatedList(
            plan.list ?? .popular,
            mediaType: plan.mediaType == .tv ? .tv : .movie,
            date: plan.date,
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
        date: SearchPlan.RelativeDate? = nil,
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
                filter: DiscoverTVSeriesFilter(
                    firstAirDateMin: day(fromToday: 1),
                    firstAirDateMax: date.flatMap { endOfYear(yearBounds(for: $0).to) },
                    includeAdult: false
                ),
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

    /// The release dates the list word beside a person asks for. Popular and
    /// trending ask for none, because discover already sorts by popularity.
    func releaseWindow(for plan: SearchPlan) -> ReleaseWindow? {
        switch plan.list?.kind {
        case .upcoming:
            guard let tomorrow = day(fromToday: 1) else {
                return nil
            }
            // "upcoming movies since 2028" starts later still.
            if case .since(let year) = plan.date, let first = startOfYear(year) {
                return ReleaseWindow(start: max(tomorrow, first), end: nil)
            }
            return ReleaseWindow(start: tomorrow, end: nil)

        case .nowPlaying, .airingToday:
            return day(fromToday: -Self.daysInCinemas).map { ReleaseWindow(start: $0, end: day(fromToday: 0)) }

        case .trending, .trendingThisWeek, .popular, .topRated, .none:
            return nil
        }
    }

    /// The years a plan's date covers. "since 2026" normally ends this year, which
    /// would leave nothing upcoming, so there the release window stands for both.
    func bounds(for plan: SearchPlan) -> (from: Int, to: Int)? {
        if case .since = plan.date, plan.list == .upcoming {
            return nil
        }
        return plan.date.map(yearBounds(for:))
    }

    /// Whether a series is one the list word beside a person asks for. A series can
    /// be on now whenever it began, so that is read from TMDb's list and not from
    /// its first air date.
    func isTVSeriesAsked(for plan: SearchPlan) async throws -> (TVSeriesListItem) -> Bool {
        if let kind = plan.list, kind == .nowPlaying || kind == .airingToday {
            let onNow = try await Set(dataSource.curatedTVSeries(kind).map(\.id))
            return { onNow.contains($0.id) }
        }
        let window = releaseWindow(for: plan)
        return { window?.contains($0.firstAirDate) ?? true }
    }

    /// Keeps the items a list word and rating floor ask for, dropping either one
    /// when nothing satisfies it.
    func narrowed<Item>(
        _ items: [Item],
        minRating: Double?,
        rating: (_ item: Item, _ minVotes: Int) -> Double?,
        into degradations: inout [SearchDegradation],
        isAsked: (Item) -> Bool
    ) -> [Item] {
        let floor = Self.sanitizedRating(minRating) ?? 0
        let asked = items.filter(isAsked)
        let candidates = asked.isEmpty ? items : asked
        let votes = floor > 0 ? [Self.ratedVoteCount, Self.fewestRatedVotes] : [0]
        let rated = votes.map { minVotes in candidates.filter { (rating($0, minVotes) ?? 0) >= floor } }
        if !items.isEmpty, asked.isEmpty || rated[0].isEmpty, !degradations.contains(.relaxedConstraints) {
            degradations.append(.relaxedConstraints)
        }
        return rated.first { !$0.isEmpty } ?? candidates
    }

    /// The years a window touches. Discover filters a movie's own release date by
    /// year only, so the caller drops the rest by date.
    func primaryReleaseYear(touching window: ReleaseWindow) -> DiscoverMovieFilter.PrimaryReleaseYearFilter {
        let first = year(of: window.start)
        return window.end.map { primaryReleaseYear(for: (from: first, to: year(of: $0))) } ?? .from(first)
    }

    /// A day-precision date counted from the day on the user's own calendar, for
    /// the same reason as ``currentYear()``.
    func day(fromToday days: Int) -> Date? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = .current
        let today = local.dateComponents([.year, .month, .day], from: now())
        return calendar().date(from: today).flatMap { calendar().date(byAdding: .day, value: days, to: $0) }
    }

    /// Answers "popular Mission Impossible movies", where the name with the list word
    /// is a title. Unless there is a title of exactly that name the list itself is
    /// the better answer: "popular movies with subtitles".
    func executeListWord(
        _ plan: SearchPlan,
        besideTitle name: String,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let isTitle = { (title: String) in TitleMatch(title: title, query: name).isExact }
        var movies: [MovieListItem] = []
        var tvSeries: [TVSeriesListItem] = []
        if name.contains(where: \.isUppercase) {
            if plan.mediaType == .tv {
                tvSeries = try await dataSource.searchTVSeries(query: name)
            } else {
                movies = try await dataSource.searchMovies(query: name)
            }
        }
        guard movies.contains(where: { isTitle($0.title) }) || tvSeries.contains(where: { isTitle($0.name) }) else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }

        let window = releaseWindow(for: plan)
        movies = narrowed(
            movies,
            minRating: plan.minRating,
            rating: Self.rating,
            into: &degradations
        ) {
            window?.contains($0.releaseDate) ?? true
        }
        if !tvSeries.isEmpty {
            tvSeries = try await narrowed(
                tvSeries,
                minRating: plan.minRating,
                rating: Self.rating,
                into: &degradations,
                isAsked: isTVSeriesAsked(for: plan)
            )
        }
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            tvSeries: cap(dedupe(tvSeries)),
            degradations: degradations
        )
    }

    /// Whether the person found for a name beside a list word is who was meant.
    ///
    /// TMDb has a person for nearly any word, and here there is the list to fall
    /// back on, so "popular movies by genre" must not become the films of Arthur
    /// Genre. Popularity separates the two by a wide margin: the people "genre",
    /// "dogs" and "friends" find have less than 0.3, and those "denzel" and
    /// "tarantino" find have more than 6.
    static func isKnownPerson(_ person: PersonListItem, named name: String) -> Bool {
        if (person.popularity ?? 0) >= 1 {
            return true
        }
        return [name, TitleExtractor.droppingRequestWords(name)].contains {
            $0.contains(" ") && TitleMatch(title: person.name, query: $0) == .exact
        }
    }

}
