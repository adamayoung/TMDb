//
//  SearchPlanExecutor+Resolution.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// A search result that carries a vote count, used to rank title matches.
protocol VoteCounted {
    var voteCount: Int? { get }
}

extension MovieListItem: VoteCounted {}
extension TVSeriesListItem: VoteCounted {}

// MARK: - Title resolution

extension SearchPlanExecutor {

    /// The resolved identity of a title-bearing query.
    enum ResolvedShow: Equatable {
        case movie(Movie.ID)
        case tvSeries(TVSeries.ID)
    }

    func credits(forTitle plan: SearchPlan) async throws -> ShowCredits? {
        // A date on a cast or crew question says which release is meant ("who
        // directed Dune in 1984").
        guard let title = plan.title,
              let show = try await resolveShow(
                  title: title,
                  mediaType: plan.mediaType,
                  released: plan.date.map(yearBounds(for:))
              )
        else {
            return nil
        }

        switch show {
        case .movie(let id): return try await dataSource.movieCredits(forMovie: id)
        case .tvSeries(let id): return try await dataSource.tvSeriesCredits(forTVSeries: id)
        }
    }

    /// Resolves a title to a movie or TV series.
    ///
    /// The title is looked up as typed. If TMDb has no title of that name that anyone
    /// knows, the words that describe it are read instead: "the 1984 Dune", "the
    /// Netflix show Dark". See `DescribedTitle`.
    ///
    /// - Parameters:
    ///   - title: The title as typed.
    ///   - mediaType: The kind of title asked for, if the prompt said.
    ///   - preferredType: The kind to choose when both kinds have a known title of
    ///     this name. Unlike `mediaType` it rules nothing out.
    ///   - released: The years the title was released in, if the prompt said.
    func resolveShow(
        title: String,
        mediaType: SearchPlan.MediaType?,
        preferring preferredType: SearchPlan.MediaType? = nil,
        released: (from: Int, to: Int)? = nil
    ) async throws -> ResolvedShow? {
        var closest = try await closestCandidate(
            title: title,
            mediaType: mediaType,
            preferring: preferredType,
            released: released
        )
        for reading in DescribedTitle.readings(of: title) {
            guard closest?.isKnownExactTitle != true else {
                break
            }
            let described = try await closestCandidate(
                title: reading.title,
                mediaType: reading.mediaType ?? mediaType,
                preferring: preferredType,
                released: reading.years.map { (from: $0.lowerBound, to: $0.upperBound) } ?? released,
                release: reading.release
            )
            if let described, closest.map(described.isCloser(than:)) ?? true {
                closest = described
            }
        }
        return closest?.show
    }

    /// Finds the result that comes closest to a title.
    ///
    /// A year at the end can be part of the title ("Blade Runner 2049") or the
    /// release year ("Dune 1984", "Dune (1984)"), so the title is searched as
    /// written first. Unless that finds an exact match, it is searched again
    /// without the year, and an exact match there wins over whatever the first
    /// search turned up.
    ///
    /// If there is still no exact match, a title with a number in it is searched
    /// again with the number in digits and then in Roman numerals, because TMDb's
    /// search for "Die Hard II" does not return "Die Hard 2". A year at the end is
    /// left out of those searches and picks the release, as in "Halloween 2 2009".
    /// Respelled results are compared with each other on score alone.
    ///
    /// A numbered title that finds only the first film of its series resolves to a
    /// later one: see `sequel(replacing:in:query:)`.
    ///
    /// - Parameters:
    ///   - title: The title as typed.
    ///   - mediaType: The kind of title asked for, if the prompt said.
    ///   - preferredType: The kind to choose when both kinds have a known title of
    ///     this name. Unlike `mediaType` it rules nothing out.
    ///   - released: The years the title was released in, if the prompt said.
    ///   - release: Which of several releases of the same name is meant, if the prompt
    ///     said.
    private func closestCandidate(
        title: String,
        mediaType: SearchPlan.MediaType?,
        preferring preferredType: SearchPlan.MediaType?,
        released: (from: Int, to: Int)?,
        release: DescribedTitle.Release? = nil
    ) async throws -> Candidate? {
        var title = title
        var released = released

        func bestMatch(for title: String, released: (from: Int, to: Int)?) async throws -> Candidate? {
            let (movies, tvSeries) = try await searchResults(title: title, released: released, mediaType: mediaType)
            if let release, let known = Self.known(release, of: title, movies: movies, tvSeries: tvSeries) {
                return known
            }
            return Self.choose(
                movie: Self.bestOrSequel(movies, query: title),
                tvSeries: Self.best(tvSeries, query: title),
                preferring: preferredType
            )
        }

        var closest = try await bestMatch(for: title, released: released)

        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        if closest?.isExact != true, words.count > 1,
           let last = words.last?.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation),
           SearchPlanLexicon.isYear(last), let year = Int(last) {
            title = words.dropLast().joined(separator: " ")
            released = (from: year, to: year)
            let withoutYear = try await bestMatch(for: title, released: released)
            if closest == nil || withoutYear?.isExact == true {
                closest = withoutYear
            }
        }

        let typedSpelling = closest
        for respelledTitle in TitleNumber.respellings(of: title) {
            guard closest?.isExact != true else {
                break
            }
            let respelled = try await bestMatch(for: respelledTitle, released: released)
            guard let respelled, respelled.score > closest?.score ?? 0 else {
                continue
            }
            if respelled.isKnownByTitle || respelled.score > (typedSpelling?.score ?? 0) * Self.typedTitleAdvantage {
                closest = respelled
            }
        }
        return closest
    }

    /// How many times the score of the typed title's result another reading's must
    /// have to replace it. TMDb can match a title the result does not carry, so
    /// "Matrix 2" already finds "The Matrix Reloaded" (12,714 votes) and must not
    /// become the obscure "Matrix II" (0). "Die Hard 2" (6,797) still replaces "Die
    /// Hard: With a Vengeance" (7,050).
    ///
    /// A result that is known by the respelled title only needs the higher score:
    /// "Halloween III: Season of the Witch" (1,652) replaces "The Nightmare Before
    /// Christmas" (11,082) for "Halloween 3".
    private static let typedTitleAdvantage = 100.0

    private struct Candidate {
        var show: ResolvedShow
        let match: TitleMatch
        let voteCount: Int
        let score: Double

        private static let fewestVotesOfKnownTitle = 10
        private static let voteAdvantageOverObscureTitle = 50

        var isExact: Bool {
            match.isExact
        }

        /// Whether it has the typed title and is not one that nobody knows. TMDb has a
        /// 2025 film called "The Barbie Movie" with one vote.
        var isKnownExactTitle: Bool {
            isExact && voteCount >= Self.fewestVotesOfKnownTitle
        }

        /// Whether its own title carries the typed one, and enough people have voted
        /// on it that this is unlikely to be a namesake nobody meant.
        var isKnownByTitle: Bool {
            match != .other && voteCount >= 100
        }

        /// Whether a result for a title without its describing words should replace one
        /// for the title with them.
        ///
        /// An exact title does, unless hardly anyone knows it beside the other: "the
        /// Mario movie" finds "The Super Mario Bros. Movie" (11,451 votes), and "Mario"
        /// is a 2018 film with 160. Any other result has to be far better known.
        func isCloser(than other: Candidate) -> Bool {
            if isExact, !other.isExact {
                return hasShareOfVotes(other.voteCount)
            }
            return score > other.score * SearchPlanExecutor.typedTitleAdvantage
        }

        /// Whether it is known well enough to be meant beside a title with some votes.
        func hasShareOfVotes(_ votes: Int) -> Bool {
            voteCount * Self.voteAdvantageOverObscureTitle >= votes
        }
    }

    /// TMDb's movies and TV series for a title, or only one of them when the media
    /// type is known.
    ///
    /// Results from the `released` years are preferred, but years that match none
    /// are ignored.
    private func searchResults(
        title: String,
        released: (from: Int, to: Int)?,
        mediaType: SearchPlan.MediaType?
    ) async throws -> (movies: [MovieListItem], tvSeries: [TVSeriesListItem]) {
        async let movieResults = mediaType == .tv ? [] : dataSource.searchMovies(query: title)
        async let tvResults = mediaType == .movie ? [] : dataSource.searchTVSeries(query: title)
        var movies = try await movieResults
        var tvSeries = try await tvResults

        if let released {
            let moviesFromYears = filterByYear(movies, bounds: released, date: \.releaseDate)
            let tvSeriesFromYears = filterByYear(tvSeries, bounds: released, date: \.firstAirDate)
            if !moviesFromYears.isEmpty || !tvSeriesFromYears.isEmpty {
                movies = moviesFromYears
                tvSeries = tvSeriesFromYears
            }
        }

        return (movies, tvSeries)
    }

    /// Chooses between a movie and a TV series, so "Breaking Bad" resolves to the
    /// series rather than the "El Camino" movie. A tie goes to the movie.
    ///
    /// An exact title of the preferred kind is kept unless the other is far better
    /// known: "shows like Fargo" means the series (3,596 votes, against 9,749 for
    /// the film), and "movies like Stranger Things" does not mean the 2013 film (86,
    /// against 22,369).
    private static func choose(
        movie: Candidate?,
        tvSeries: Candidate?,
        preferring preferredType: SearchPlan.MediaType?
    ) -> Candidate? {
        guard let movie, let tvSeries else {
            return movie ?? tvSeries
        }
        let movieAdvantage = preferredType == .movie && movie.isExact ? preferredTypeAdvantage : 1
        let tvAdvantage = preferredType == .tv && tvSeries.isExact ? preferredTypeAdvantage : 1
        return tvSeries.score * tvAdvantage > movie.score * movieAdvantage ? tvSeries : movie
    }

    /// Twenty keeps the series "Limitless", with a twelfth of the film's votes, and
    /// lets go of the film "Bates Motel", with a twentieth of the series'.
    private static let preferredTypeAdvantage = 20.0

    /// The best-scoring candidate among the top results, by `TitleMatch.score(voteCount:)`.
    /// Equal scores keep TMDb's order. Only the top 8 results are scanned, so a
    /// title TMDb ranks lower than that is missed.
    ///
    /// A result is scored on whichever of its names matches best, so a film typed
    /// by its original title ("La vita è bella") is as exact a match as an
    /// obscure film that has that as its only title.
    private static func best(_ movies: [MovieListItem], query: String) -> Candidate? {
        best(movies, query: query, names: { [$0.title, $0.originalTitle] }, show: { .movie($0.id) })
    }

    private static func best(_ tvSeries: [TVSeriesListItem], query: String) -> Candidate? {
        best(tvSeries, query: query, names: { [$0.name, $0.originalName] }, show: { .tvSeries($0.id) })
    }

    private static func best<Item: VoteCounted>(
        _ items: [Item],
        query: String,
        names: (Item) -> [String],
        show: (Item) -> ResolvedShow
    ) -> Candidate? {
        var best: Candidate?
        for item in items.prefix(searchDepth) {
            for name in names(item) {
                let match = TitleMatch(title: name, query: query)
                let score = match.score(voteCount: item.voteCount)
                if best.map({ score > $0.score }) ?? true {
                    best = Candidate(show: show(item), match: match, voteCount: item.voteCount ?? 0, score: score)
                }
            }
        }
        return best
    }

    /// How many of TMDb's results are considered.
    private static let searchDepth = 8

}

// MARK: - Numbered sequels

extension SearchPlanExecutor {

    /// The best movie for a title, or the sequel meant by its number.
    private static func bestOrSequel(_ movies: [MovieListItem], query: String) -> Candidate? {
        guard var movie = best(movies, query: query) else {
            return nil
        }
        if let sequel = sequel(replacing: movie, in: movies, query: query) {
            movie.show = sequel.show
        }
        return movie
    }

    /// The film to use instead when the best match for a numbered title is plainly not
    /// it: "Thor: Ragnarok" when "Thor 3" matched "Thor", which has more votes.
    ///
    /// That is TMDb's first result ("The Empire Strikes Back" for "Star Wars V"), or
    /// else the best-known film whose title begins with the series' title. Either needs
    /// at least a tenth of the votes, which lets in "Avatar: Fire and Ash" (4,880,
    /// against 35,296 for "Avatar") and keeps "The Thing with Two Heads" (49) from
    /// being the sequel to "The Thing" (3,438).
    ///
    /// TV series are left alone, because the number typed after one is usually a
    /// season.
    private static func sequel(
        replacing bestMatch: Candidate,
        in movies: [MovieListItem],
        query: String
    ) -> Candidate? {
        guard bestMatch.match == .other, let numberedTitle = NumberedTitle(query) else {
            return nil
        }

        func relations(of movie: MovieListItem) -> [NumberedTitle.Relation] {
            [movie.title, movie.originalTitle].map(numberedTitle.relation(to:))
        }

        let results = movies.prefix(searchDepth)
        let possibleSequels = results.filter { !relations(of: $0).contains(.differentFilm) }
        guard !possibleSequels.contains(where: { .movie($0.id) == bestMatch.show }) else {
            return nil
        }

        let firstResult = possibleSequels.filter { $0.id == results.first?.id }
        let sameSeries = possibleSequels.filter { relations(of: $0).contains(.sameSeries) }
        return [firstResult, sameSeries]
            .compactMap { best($0, query: query) }
            .first { $0.score * 10 >= bestMatch.score }
    }

}

// MARK: - The original and the remake

extension SearchPlanExecutor {

    /// The earliest or latest of the results that have the title, or nil when none do.
    ///
    /// TMDb has obscure namesakes older and newer than nearly every well-known title,
    /// so one counts only with a fiftieth of the votes of the best known. That leaves
    /// out a 2025 "Nosferatu" (1 vote, against 4,299) and keeps the 1937 "A Star Is
    /// Born" (252, against 12,588).
    private static func known(
        _ release: DescribedTitle.Release,
        of title: String,
        movies: [MovieListItem],
        tvSeries: [TVSeriesListItem]
    ) -> Candidate? {
        let datedMovies = movies.prefix(searchDepth).map { (date: $0.releaseDate, candidate: best([$0], query: title)) }
        let datedSeries = tvSeries.prefix(searchDepth)
            .map { (date: $0.firstAirDate, candidate: best([$0], query: title)) }

        let namesakes = (datedMovies + datedSeries).compactMap { date, candidate in
            candidate.flatMap { $0.isExact ? (date: date, candidate: $0) : nil }
        }
        let mostVotes = namesakes.map(\.candidate.voteCount).max() ?? 0
        let known = namesakes.compactMap { date, candidate in
            candidate.hasShareOfVotes(mostVotes) ? date.map { (date: $0, candidate: candidate) } : nil
        }
        switch release {
        case .earliest: return known.min { $0.date < $1.date }?.candidate
        case .latest: return known.max { $0.date < $1.date }?.candidate
        }
    }

}
