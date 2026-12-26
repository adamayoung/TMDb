//
//  DiscoverMovieFilter.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A filter for discovering movies.
///
public struct DiscoverMovieFilter: Equatable, Hashable, Sendable {

    ///
    /// A list of Person identifiers who have appeared in the movie.
    ///
    public let people: [Person.ID]?

    ///
    /// The original language of the movie.
    ///
    public let originalLanguage: String?

    ///
    /// A list of genre identifiers associated with the movie.
    ///
    public let genres: [Genre.ID]?

    ///
    /// A list of genre identifiers to exclude.
    ///
    public let withoutGenres: [Genre.ID]?

    ///
    /// The date of movie release.
    ///
    public let primaryReleaseYear: PrimaryReleaseYearFilter?

    ///
    /// Minimum vote average score.
    ///
    public let voteAverageMin: Double?

    ///
    /// Maximum vote average score.
    ///
    public let voteAverageMax: Double?

    ///
    /// Minimum number of votes.
    ///
    public let voteCountMin: Int?

    ///
    /// Maximum number of votes.
    ///
    public let voteCountMax: Int?

    ///
    /// A list of production company identifiers.
    ///
    public let companies: [Company.ID]?

    ///
    /// A list of keyword identifiers to include.
    ///
    public let keywords: [Keyword.ID]?

    ///
    /// A list of keyword identifiers to exclude.
    ///
    public let withoutKeywords: [Keyword.ID]?

    ///
    /// Minimum runtime.
    ///
    public let runtimeMin: Duration?

    ///
    /// Maximum runtime.
    ///
    public let runtimeMax: Duration?

    ///
    /// Include adult content.
    ///
    public let includeAdult: Bool?

    ///
    /// Include video content.
    ///
    public let includeVideo: Bool?

    ///
    /// A list of watch provider identifiers.
    ///
    public let watchProviders: [WatchProvider.ID]?

    ///
    /// ISO-3166-1 watch region code.
    ///
    public let watchRegion: String?

    ///
    /// Certification rating (e.g., "PG-13").
    ///
    public let certification: String?

    ///
    /// Minimum certification rating.
    ///
    public let certificationMin: String?

    ///
    /// Maximum certification rating.
    ///
    public let certificationMax: String?

    ///
    /// Country for certification filter (ISO-3166-1).
    ///
    public let certificationCountry: String?

    ///
    /// Release type filter.
    ///
    /// ``ReleaseType/unknown`` is decode-only: a filter containing it makes
    /// ``DiscoverService/movies(filter:sortedBy:page:language:)`` throw
    /// ``TMDbError/badRequest(_:)``.
    ///
    public let releaseTypes: [ReleaseType]?

    ///
    /// A list of cast member Person identifiers to filter by.
    ///
    public let withCast: [Person.ID]?

    ///
    /// A list of crew member Person identifiers to filter by.
    ///
    public let withCrew: [Person.ID]?

    ///
    /// Filter by origin country (ISO-3166-1).
    ///
    public let withOriginCountry: String?

    ///
    /// A list of production company identifiers to exclude.
    ///
    public let withoutCompanies: [Company.ID]?

    ///
    /// Filter by watch monetization type.
    ///
    public let watchMonetizationTypes: [WatchMonetizationType]?

    ///
    /// Minimum movie release date (any release type).
    ///
    /// Interpreted as its GMT calendar day.
    ///
    public let releaseDateMin: Date?

    ///
    /// Maximum movie release date (any release type).
    ///
    /// Interpreted as its GMT calendar day.
    ///
    public let releaseDateMax: Date?

    ///
    /// A list of watch provider identifiers to exclude.
    ///
    public let withoutWatchProviders: [WatchProvider.ID]?

    ///
    /// The logical operator used to join ``genres``.
    ///
    /// When `nil`, genres are combined using a logical AND (comma), matching
    /// the default TMDb behaviour.
    ///
    public let genresJoin: DiscoverFilterJoin?

    ///
    /// The logical operator used to join ``keywords``.
    ///
    /// When `nil`, keywords are combined using a logical AND (comma), matching
    /// the default TMDb behaviour.
    ///
    public let keywordsJoin: DiscoverFilterJoin?

    ///
    /// The logical operator used to join ``companies``.
    ///
    /// When `nil`, companies are combined using a logical AND (comma), matching
    /// the default TMDb behaviour.
    ///
    public let companiesJoin: DiscoverFilterJoin?

    ///
    /// The country whose release date each movie is returned with
    /// (ISO-3166-1).
    ///
    /// Sent as TMDb's `region` parameter. When set, each result's
    /// ``MovieListItem/releaseDate`` is the movie's release date in this
    /// country rather than its primary release date. On its own it does not
    /// change which movies are returned.
    ///
    /// Combined with ``releaseDateMin`` or ``releaseDateMax`` it also narrows
    /// the results: the date range is then matched against this country's
    /// releases only, and ``releaseTypes`` against this country's releases in
    /// that range. Without a date range, ``releaseTypes`` and the country
    /// together do not narrow the results.
    ///
    /// This is not ``watchRegion``, which only selects the country used by the
    /// watch provider filters. TMDb ignores a country code it does not
    /// recognise.
    ///
    public let country: String?

    ///
    /// Creates a discover movies filter.
    ///
    /// - Parameters:
    ///   - people: A list of Person identifiers which to return only
    ///     movies they have appeared in.
    ///   - originalLanguage: The original language of the movie.
    ///   - genres: A list of genre identifiers associated with the
    ///     movie.
    ///   - withoutGenres: A list of genre identifiers to exclude.
    ///   - primaryReleaseYear: The date of movie release.
    ///   - voteAverageMin: Minimum vote average score.
    ///   - voteAverageMax: Maximum vote average score.
    ///   - voteCountMin: Minimum number of votes.
    ///   - voteCountMax: Maximum number of votes.
    ///   - companies: A list of production company identifiers.
    ///   - keywords: A list of keyword identifiers to include.
    ///   - withoutKeywords: A list of keyword identifiers to exclude.
    ///   - runtimeMin: Minimum runtime.
    ///   - runtimeMax: Maximum runtime.
    ///   - includeAdult: Include adult content.
    ///   - includeVideo: Include video content.
    ///   - watchProviders: A list of watch provider identifiers.
    ///   - watchRegion: ISO-3166-1 watch region code.
    ///   - certification: Certification rating (e.g., "PG-13").
    ///   - certificationMin: Minimum certification rating.
    ///   - certificationMax: Maximum certification rating.
    ///   - certificationCountry: Country for certification filter.
    ///   - releaseTypes: Release type filter.
    ///   - withCast: A list of cast member Person identifiers.
    ///   - withCrew: A list of crew member Person identifiers.
    ///   - withOriginCountry: Filter by origin country.
    ///   - withoutCompanies: Production company identifiers to exclude.
    ///   - watchMonetizationTypes: Filter by monetization type.
    ///   - releaseDateMin: Minimum movie release date (any release type). Interpreted as its GMT calendar day.
    ///   - releaseDateMax: Maximum movie release date (any release type). Interpreted as its GMT calendar day.
    ///   - withoutWatchProviders: Watch provider identifiers to exclude.
    ///   - genresJoin: The logical operator used to join ``genres``.
    ///   - keywordsJoin: The logical operator used to join ``keywords``.
    ///   - country: The country whose release date each movie is returned
    ///     with (ISO-3166-1).
    ///   - companiesJoin: The logical operator used to join ``companies``.
    ///
    public init(
        people: [Person.ID]? = nil,
        originalLanguage: String? = nil,
        genres: [Genre.ID]? = nil,
        withoutGenres: [Genre.ID]? = nil,
        primaryReleaseYear: PrimaryReleaseYearFilter? = nil,
        voteAverageMin: Double? = nil,
        voteAverageMax: Double? = nil,
        voteCountMin: Int? = nil,
        voteCountMax: Int? = nil,
        companies: [Company.ID]? = nil,
        keywords: [Keyword.ID]? = nil,
        withoutKeywords: [Keyword.ID]? = nil,
        runtimeMin: Duration? = nil,
        runtimeMax: Duration? = nil,
        includeAdult: Bool? = nil,
        includeVideo: Bool? = nil,
        watchProviders: [WatchProvider.ID]? = nil,
        watchRegion: String? = nil,
        certification: String? = nil,
        certificationMin: String? = nil,
        certificationMax: String? = nil,
        certificationCountry: String? = nil,
        releaseTypes: [ReleaseType]? = nil,
        withCast: [Person.ID]? = nil,
        withCrew: [Person.ID]? = nil,
        withOriginCountry: String? = nil,
        withoutCompanies: [Company.ID]? = nil,
        watchMonetizationTypes: [WatchMonetizationType]? = nil,
        releaseDateMin: Date? = nil,
        releaseDateMax: Date? = nil,
        withoutWatchProviders: [WatchProvider.ID]? = nil,
        genresJoin: DiscoverFilterJoin? = nil,
        keywordsJoin: DiscoverFilterJoin? = nil,
        country: String? = nil,
        companiesJoin: DiscoverFilterJoin? = nil
    ) {
        self.people = people
        self.originalLanguage = originalLanguage
        self.genres = genres
        self.withoutGenres = withoutGenres
        self.primaryReleaseYear = primaryReleaseYear
        self.voteAverageMin = voteAverageMin
        self.voteAverageMax = voteAverageMax
        self.voteCountMin = voteCountMin
        self.voteCountMax = voteCountMax
        self.companies = companies
        self.keywords = keywords
        self.withoutKeywords = withoutKeywords
        self.runtimeMin = runtimeMin
        self.runtimeMax = runtimeMax
        self.includeAdult = includeAdult
        self.includeVideo = includeVideo
        self.watchProviders = watchProviders
        self.watchRegion = watchRegion
        self.certification = certification
        self.certificationMin = certificationMin
        self.certificationMax = certificationMax
        self.certificationCountry = certificationCountry
        self.releaseTypes = releaseTypes
        self.withCast = withCast
        self.withCrew = withCrew
        self.withOriginCountry = withOriginCountry
        self.withoutCompanies = withoutCompanies
        self.watchMonetizationTypes = watchMonetizationTypes
        self.releaseDateMin = releaseDateMin
        self.releaseDateMax = releaseDateMax
        self.withoutWatchProviders = withoutWatchProviders
        self.genresJoin = genresJoin
        self.keywordsJoin = keywordsJoin
        self.country = country
        self.companiesJoin = companiesJoin
    }

}

public extension DiscoverMovieFilter {

    ///
    /// A release year filter.
    ///
    enum PrimaryReleaseYearFilter: Equatable, Hashable, Sendable {

        ///
        /// On a specific year.
        ///
        case on(Int)

        ///
        /// From a specific year.
        ///
        case from(Int)

        ///
        /// Up to a specific year.
        ///
        case upTo(Int)

        ///
        /// Between specific years.
        ///
        case between(start: Int, end: Int)

        func dateBounds() -> (gte: String?, lte: String?) {
            switch self {
            case .on(let year):
                ("\(year)-01-01", "\(year)-12-31")

            case .from(let year):
                ("\(year)-01-01", nil)

            case .upTo(let year):
                (nil, "\(year)-12-31")

            case .between(let start, let end):
                ("\(start)-01-01", "\(end)-12-31")
            }
        }
    }

}
