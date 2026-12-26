//
//  SearchPlanExecutor+Similar.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// What a title is about, used to find titles like it.
struct TitleTraits: Equatable {

    let genreIDs: [Genre.ID]
    let keywordIDs: [Keyword.ID]

}

/// A movie or TV series in a list, with what a prompt can filter it by.
protocol ListedShow: Identifiable, Sendable {
    var genreIDs: [Genre.ID] { get }
    var voteAverage: Double? { get }
    var voteCount: Int? { get }
    var firstShown: Date? { get }
    var popularity: Double? { get }
}

extension MovieListItem: ListedShow {
    var firstShown: Date? {
        releaseDate
    }
}

extension TVSeriesListItem: ListedShow {
    var firstShown: Date? {
        firstAirDate
    }
}

// MARK: - Similar

extension SearchPlanExecutor {

    /// How many pages of 20 are read when the first cannot be used as it is.
    private static let similarPageLimit = 3

    /// Finds titles like the plan's title.
    ///
    /// The plan's media type is the kind to return. The title is looked up among
    /// movies and TV series alike, because "shows like Inception" names a movie.
    func executeSimilar(
        _ names: WeighedNames,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let plan = names.plan
        guard let title = plan.title,
              let show = try await resolveShow(
                  title: title,
                  mediaType: plan.titleMediaType,
                  preferring: plan.mediaType
              )
        else {
            return NaturalLanguageSearchResult(interpretation: plan.title)
        }

        if names.needsDiscover,
           let result = try await executeSimilar(to: show, among: names, degradations: &degradations) {
            return result
        }

        var taste = try await taste(for: plan, mediaType: plan.mediaType ?? show.mediaType, into: &degradations)
        taste.minRating = Self.sanitizedRating(taste.minRating)
        let filter = SimilarFilter(bounds: plan.date.map(yearBounds(for:)), taste: taste)
        var (movies, tvSeries) = try await titles(like: show, for: plan, filter: filter, into: &degradations)

        movies = narrowed(movies, by: filter, into: &degradations)
        tvSeries = narrowed(tvSeries, by: filter, into: &degradations)
        var found = TitleSearch(movies: movies, tvSeries: tvSeries)
        if try await !narrowRuntime(of: &found, by: plan), !degradations.contains(.relaxedConstraints) {
            degradations.append(.relaxedConstraints)
        }
        movies = applyExclusions(found.movies, plan: plan, name: { $0.title }, into: &degradations)
        tvSeries = applyExclusions(tvSeries, plan: plan, name: { $0.name }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.title,
            movies: ordered(cap(movies), for: plan.list),
            tvSeries: ordered(cap(tvSeries), for: plan.list),
            degradations: degradations
        )
    }

    /// Puts the titles in order of popularity for "popular movies like Inception". They
    /// are chosen for being like the title first, or daily soaps would take their place.
    private func ordered<Item: ListedShow>(_ items: [Item], for list: SearchPlan.ListKind?) -> [Item] {
        guard let list, [.popular, .trending, .trendingThisWeek].contains(list) else {
            return items
        }
        return items.enumerated()
            .sorted { ($1.element.popularity ?? 0, $0.offset) < ($0.element.popularity ?? 0, $1.offset) }
            .map(\.element)
    }

    /// Finds titles like a movie or TV series, of the kind the plan asks for.
    ///
    /// Those TMDb recommends are nearly all out already, so with a list word such as
    /// "upcoming", or a date after this year, they are only used when no title shares
    /// anything with this one.
    private func titles(
        like show: ResolvedShow,
        for plan: SearchPlan,
        filter: SimilarFilter,
        into degradations: inout [SearchDegradation]
    ) async throws -> (movies: [MovieListItem], tvSeries: [TVSeriesListItem]) {
        var filter = filter
        let isAhead = plan.list == .upcoming || isDatedAfterThisYear(plan)
        if isAhead || plan.list.map(SearchPlanLexicon.isAboutReleaseDates) ?? false {
            let released = try await titles(sharingTraitsOf: show, for: plan)
            guard released.movies.isEmpty, released.tvSeries.isEmpty else {
                degradations.append(.similarityApproximated)
                return released
            }
            degradations.append(.relaxedConstraints)
            // "Upcoming in 2027" is one condition, and "in cinemas from the 90s" is two.
            if isAhead {
                filter.bounds = nil
            }
        }

        let release = TitleRelease(bounds: filter.bounds)
        switch (show, plan.mediaType) {
        case (.movie(let id), .tv):
            degradations.append(.similarityApproximated)
            return try await ([], tvSeriesSharing(dataSource.traits(ofMovie: id), release: release))

        case (.tvSeries(let id), .movie):
            degradations.append(.similarityApproximated)
            return try await (moviesSharing(dataSource.traits(ofTVSeries: id), release: release), [])

        case (.movie(let id), _):
            return try await (recommendations(filter) {
                try await dataSource.recommendedMovies(forMovie: id, page: $0)
            }, [])

        case (.tvSeries(let id), _):
            return try await ([], recommendations(filter) {
                try await dataSource.recommendedTVSeries(forTVSeries: id, page: $0)
            })
        }
    }

    /// TMDb's recommendations cannot be filtered, so with a filter more pages are read
    /// until there are enough results that pass it. Those from other years are left
    /// out, and those that only fail the rest are for the caller to drop.
    private func recommendations<Item: ListedShow>(
        _ filter: SimilarFilter,
        page: (Int) async throws -> [Item]
    ) async throws -> [Item] {
        var matching: [Item] = []
        for number in 1 ... (filter.isEmpty ? 1 : Self.similarPageLimit) {
            let items = try await page(number)
            matching = dedupe(matching + filterByYear(items, bounds: filter.bounds, date: \.firstShown))
            guard !items.isEmpty, matching.filter(filter.isAsked).count < resultLimit else {
                break
            }
        }
        return matching
    }

    private func narrowed<Item: ListedShow>(
        _ items: [Item],
        by filter: SimilarFilter,
        into degradations: inout [SearchDegradation]
    ) -> [Item] {
        let taste = filter.taste.attainable(among: items.map(\.genreIDs))
        let narrowed = narrowed(
            items,
            minRating: taste.minRating,
            rating: { ($0.voteCount ?? 0) >= $1 ? $0.voteAverage : nil },
            into: &degradations,
            isAsked: { taste.matches($0.genreIDs) }
        )
        noteRelaxed(taste, from: filter.taste, into: &degradations)
        return narrowed
    }

}

/// What a prompt asks of the titles like another one: "90s comedies like Superbad".
private struct SimilarFilter {

    var bounds: (from: Int, to: Int)?
    let taste: SearchPlanExecutor.Taste

    var isEmpty: Bool {
        bounds == nil && taste.genreIDs.isEmpty && taste.minRating == nil
    }

    func isAsked(_ item: some ListedShow) -> Bool {
        let minRating = taste.minRating
        let hasVotes = minRating == nil || (item.voteCount ?? 0) >= SearchPlanExecutor.ratedVoteCount
        return taste.matches(item.genreIDs) && hasVotes && (item.voteAverage ?? 0) >= (minRating ?? 0)
    }

}

// MARK: - By genres and keywords

/// When the titles that share something with another came out, or have an episode on.
private struct TitleRelease {

    var bounds: (from: Int, to: Int)?
    var window: SearchPlanExecutor.ReleaseWindow?
    var episodes: (first: Date, last: Date)?

    /// A film in cinemas now shares everything with itself, and is not asked for.
    var excluded: SearchPlanExecutor.ResolvedShow?

    /// Whether nothing it covers is out yet.
    var isAhead = false

    /// Votes put the best known first, and hardly anyone has voted for what is new.
    var isByPopularity: Bool {
        window != nil || episodes != nil || isAhead
    }

    func includes(_ item: some ListedShow) -> Bool {
        window?.contains(item.firstShown) ?? true
    }

}

extension SearchPlanExecutor {

    /// Finds titles that share genres and keywords with one, and came out when the
    /// plan's list word says: "upcoming movies like Dune".
    private func titles(
        sharingTraitsOf show: ResolvedShow,
        for plan: SearchPlan
    ) async throws -> (movies: [MovieListItem], tvSeries: [TVSeriesListItem]) {
        let traits: TitleTraits
        let kind: SearchPlan.MediaType
        switch show {
        case .movie(let id):
            traits = try await dataSource.traits(ofMovie: id)
            kind = plan.mediaType == .tv ? .tv : .movie

        case .tvSeries(let id):
            traits = try await dataSource.traits(ofTVSeries: id)
            kind = plan.mediaType == .movie ? .movie : .tv
        }

        var release = TitleRelease(
            bounds: bounds(for: plan),
            window: releaseWindow(for: plan),
            excluded: show,
            isAhead: isDatedAfterThisYear(plan)
        )
        guard kind == .tv else {
            return try await (moviesSharing(traits, release: release), [])
        }
        // A series on now can have begun in any year.
        if plan.list != .upcoming {
            release.window = nil
            release.episodes = episodeDates(for: plan)
        }
        return try await ([], tvSeriesSharing(traits, release: release))
    }

    private func moviesSharing(_ traits: TitleTraits, release: TitleRelease) async throws -> [MovieListItem] {
        let dataSource = dataSource
        let years = release.bounds.map(primaryReleaseYear(for:))
            ?? release.window.map(primaryReleaseYear(touching:))
        return try await titlesSharing(traits, mediaType: .movie) { genres, keywords, page in
            try await dataSource.discoverMovies(
                filter: DiscoverMovieFilter(
                    genres: genres,
                    primaryReleaseYear: years,
                    keywords: keywords,
                    includeAdult: false,
                    releaseDateMin: release.window?.start,
                    releaseDateMax: release.window?.end,
                    genresJoin: .or,
                    keywordsJoin: .or
                ),
                sortedBy: release.isByPopularity ? .popularity(descending: true) : .voteCount(descending: true),
                page: page
            ).filter { release.includes($0) && release.excluded != .movie($0.id) }
        }
    }

    private func tvSeriesSharing(_ traits: TitleTraits, release: TitleRelease) async throws -> [TVSeriesListItem] {
        let dataSource = dataSource
        let from = [release.bounds.flatMap { startOfYear($0.from) }, release.window?.start].compactMap(\.self).max()
        let upTo = release.bounds.flatMap { endOfYear($0.to) }
        return try await titlesSharing(traits, mediaType: .tv) { genres, keywords, page in
            try await dataSource.discoverTVSeries(
                filter: DiscoverTVSeriesFilter(
                    genres: genres,
                    firstAirDateMin: from,
                    firstAirDateMax: upTo,
                    airDateMin: release.episodes?.first,
                    airDateMax: release.episodes?.last,
                    keywords: keywords,
                    includeAdult: false,
                    genresJoin: .or,
                    keywordsJoin: .or
                ),
                sortedBy: release.isByPopularity ? .popularity(descending: true) : .voteCount(descending: true),
                page: page
            ).filter { release.includes($0) && release.excluded != .tvSeries($0.id) }
        }
    }

    /// Finds titles of one kind that share a genre and a keyword with a title, or only
    /// a genre when none share both. Those sharing the most genres come first, and the
    /// best known first among those.
    private func titlesSharing<Item: ListedShow>(
        _ traits: TitleTraits,
        mediaType: SearchPlan.MediaType,
        discover: @escaping @Sendable ([Genre.ID]?, [Keyword.ID]?, Int) async throws -> [Item]
    ) async throws -> [Item] {
        let genreIDs = GenreLexicon.equivalents(of: traits.genreIDs, for: mediaType)
        let genres = genreIDs.isEmpty ? nil : genreIDs

        for keywords in [traits.keywordIDs, []] where genres != nil || !keywords.isEmpty {
            async let first = discover(genres, keywords.isEmpty ? nil : keywords, 1)
            async let second = discover(genres, keywords.isEmpty ? nil : keywords, 2)
            async let third = discover(genres, keywords.isEmpty ? nil : keywords, Self.similarPageLimit)
            let items = try await dedupe(first + second + third)
            guard items.isEmpty else {
                return ranked(items) { GenreLexicon.sharedCount($0, traits.genreIDs) }
            }
        }
        return []
    }

}
