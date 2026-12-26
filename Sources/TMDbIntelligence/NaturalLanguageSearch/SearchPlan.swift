//
//  SearchPlan.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A structured interpretation of a natural-language search prompt.
///
/// A `SearchPlan` is produced from a prompt on device — deterministically via
/// Apple's Natural Language framework, or, for fuzzier prompts on devices with
/// Apple Intelligence, by an on-device language model — and then executed
/// deterministically against TMDb services. It contains natural-language
/// operands (names, symbolic dates) rather than TMDb identifiers, which are
/// resolved during execution.
///
public struct SearchPlan: Sendable, Equatable {

    ///
    /// The kind of search the prompt describes.
    ///
    /// This vocabulary grows as the planner learns to recognise new kinds of
    /// request, so it is a struct with static members rather than an enum: a new
    /// intent can ship in a **minor** release without breaking a `switch` you
    /// have already written. Match the intents you handle and cover the rest with
    /// a `default:`.
    ///
    public struct Intent: Sendable, Equatable, Hashable, CustomStringConvertible {

        enum Kind: Hashable {
            case find
            case browse
            case byPerson
            case castOf
            case crewRole
            case similar
            case list
            case mood
        }

        let kind: Kind

        private init(kind: Kind) {
            self.kind = kind
        }

        /// Look up a title or name directly (a bare query, like a normal search).
        public static let find = Intent(kind: .find)

        /// Browse/filter movies or TV series by attributes.
        public static let browse = Intent(kind: .browse)

        /// Movies or TV series featuring particular people.
        public static let byPerson = Intent(kind: .byPerson)

        /// The cast of a particular title.
        public static let castOf = Intent(kind: .castOf)

        /// People in a particular crew role for a title.
        public static let crewRole = Intent(kind: .crewRole)

        /// Titles similar to a particular title, which can be of the other kind, as
        /// in "shows like Inception".
        public static let similar = Intent(kind: .similar)

        /// A top-level curated list (trending, popular, and so on).
        public static let list = Intent(kind: .list)

        /// A subjective mood mapped to genres.
        public static let mood = Intent(kind: .mood)

        ///
        /// A textual representation of the intent.
        ///
        public var description: String {
            switch kind {
            case .find: "find"
            case .browse: "browse"
            case .byPerson: "byPerson"
            case .castOf: "castOf"
            case .crewRole: "crewRole"
            case .similar: "similar"
            case .list: "list"
            case .mood: "mood"
            }
        }

    }

    ///
    /// Whether the prompt is about movies, TV series, or people.
    ///
    public enum MediaType: Sendable, Equatable {

        /// Movies.
        case movie

        /// TV series.
        case tv

        /// People.
        case person
    }

    ///
    /// A symbolic date constraint resolved to concrete bounds during execution.
    ///
    /// The model emits symbolic values; date arithmetic is performed in code
    /// against an injected reference date so behaviour is deterministic.
    ///
    public enum RelativeDate: Sendable, Equatable {

        /// The current calendar year.
        case thisYear

        /// The calendar year before the current one.
        case lastYear

        /// Recent releases (a small trailing window).
        case recent

        /// The last `n` years up to the reference date.
        case lastNYears(Int)

        /// A decade identified by its first year, for example `1990`.
        case decade(Int)

        /// A single, explicit year.
        case exactYear(Int)

        /// An inclusive range between two years.
        case between(start: Int, end: Int)

        /// A year and every year after it, up to the reference date.
        case since(Int)

        /// A year and every year before it.
        case upTo(Int)
    }

    ///
    /// A top-level curated list.
    ///
    /// TMDb adds curated lists over time, so this is a struct with static members
    /// rather than an enum: a new list kind can ship in a **minor** release
    /// without breaking a `switch` you have already written. Match the kinds you
    /// handle and cover the rest with a `default:`.
    ///
    public struct ListKind: Sendable, Equatable, Hashable, CustomStringConvertible {

        enum Kind: Hashable {
            case trending
            case trendingThisWeek
            case popular
            case topRated
            case nowPlaying
            case upcoming
            case airingToday
        }

        let kind: Kind

        private init(kind: Kind) {
            self.kind = kind
        }

        /// Titles trending today.
        public static let trending = ListKind(kind: .trending)

        /// Titles trending over the last seven days.
        public static let trendingThisWeek = ListKind(kind: .trendingThisWeek)

        /// Popular titles.
        public static let popular = ListKind(kind: .popular)

        /// Top-rated titles.
        public static let topRated = ListKind(kind: .topRated)

        /// Movies now playing in cinemas.
        public static let nowPlaying = ListKind(kind: .nowPlaying)

        /// Movies not released yet, or TV series that have not started.
        public static let upcoming = ListKind(kind: .upcoming)

        /// TV series airing today.
        public static let airingToday = ListKind(kind: .airingToday)

        ///
        /// A textual representation of the list kind.
        ///
        public var description: String {
            switch kind {
            case .trending: "trending"
            case .trendingThisWeek: "trendingThisWeek"
            case .popular: "popular"
            case .topRated: "topRated"
            case .nowPlaying: "nowPlaying"
            case .upcoming: "upcoming"
            case .airingToday: "airingToday"
            }
        }

    }

    ///
    /// The kind of search the prompt describes.
    ///
    public internal(set) var intent: Intent

    ///
    /// Whether the prompt is in scope (about movies, TV series, or people).
    ///
    public let isInScope: Bool

    ///
    /// The media type the prompt concerns, if determinable.
    ///
    /// For the ``Intent/similar`` intent this is the kind of title to return, not
    /// the kind `title` is.
    ///
    public internal(set) var mediaType: MediaType?

    ///
    /// A movie or TV series title mentioned in the prompt.
    ///
    public let title: String?

    /// The kind `title` is, when a similar prompt says so and may ask for the other
    /// kind: "movies like the show Fargo".
    var titleMediaType: MediaType?

    /// The whole prompt, when it may be a title instead of the question this plan
    /// reads in it: "Death Cast", "Who Shot Pat?".
    var promptAsTitle: String?

    ///
    /// People named in the prompt, resolved to identifiers during execution.
    ///
    public internal(set) var people: [String]

    ///
    /// A crew role named in the prompt, for example `"Director"`.
    ///
    /// `"Creator"` asks for the creators of a TV series, or the director of a movie.
    ///
    /// - Note: For the ``Intent/byPerson`` intent this narrows movies to those the
    ///   person has a credit in that job on. A person with no such credit gives their
    ///   other work, with ``SearchDegradation/relaxedConstraints``. TV series are not
    ///   narrowed to the job: they are those the person had any crew credit on.
    ///
    public let crewRole: String?

    /// Whether `crewRole` is only what "movies by X" suggests, and not a job the
    /// prompt names. What X is known for decides then.
    var isCrewRoleImplied = false

    ///
    /// Genre names mentioned in the prompt.
    ///
    public internal(set) var genres: [String]

    ///
    /// Titles or franchises to exclude from results.
    ///
    public let excludeTitles: [String]

    ///
    /// Production company names mentioned in the prompt.
    ///
    public let companies: [String]

    ///
    /// The language the titles were made in, as an ISO 639-1 code.
    ///
    /// Set for a prompt that names a language, so `"French films"` gives `"fr"`.
    ///
    public let originalLanguage: String?

    ///
    /// The country the titles come from, as an ISO 3166-1 code.
    ///
    /// Set for a prompt that names a nationality which is not also a language, so
    /// `"British tv shows"` gives `"GB"`.
    ///
    public let originCountry: String?

    ///
    /// A subjective mood term mapped to genres during execution.
    ///
    public internal(set) var moodTerm: String?

    ///
    /// A symbolic date constraint.
    ///
    public internal(set) var date: RelativeDate?

    ///
    /// A minimum runtime in minutes.
    ///
    /// The shortest runtime that matches, so `"at least 2 hours"` gives `120` and
    /// `"over 2 hours"` gives `121`.
    ///
    public let runtimeMinMinutes: Int?

    ///
    /// A maximum runtime in minutes.
    ///
    public let runtimeMaxMinutes: Int?

    ///
    /// A minimum average rating, from `0` to `10`.
    ///
    public internal(set) var minRating: Double?

    ///
    /// The curated list requested, when `intent` is ``Intent/list``.
    ///
    /// For ``Intent/byPerson`` it is the list word the prompt used beside the
    /// person, as in "upcoming Tom Hanks movies". ``ListKind/upcoming`` and
    /// ``ListKind/nowPlaying`` narrow that person's titles by release date. For
    /// ``Intent/browse`` they do the same for movies with a genre, runtime or rating,
    /// as in "upcoming movies over 2 hours".
    ///
    /// For ``Intent/similar`` it is the list word beside the title, as in "popular
    /// movies like Inception". ``ListKind/popular`` and ``ListKind/trending`` put the
    /// similar titles in order of popularity. Those about release dates, such as
    /// ``ListKind/upcoming``, narrow them by date.
    ///
    public let list: ListKind?

    ///
    /// Creates a search plan.
    ///
    /// - Parameters:
    ///   - intent: The kind of search the prompt describes.
    ///   - isInScope: Whether the prompt is about movies, TV series, or people.
    ///   - mediaType: The media type the prompt concerns.
    ///   - title: A movie or TV series title mentioned in the prompt.
    ///   - people: People named in the prompt.
    ///   - crewRole: A crew role named in the prompt.
    ///   - genres: Genre names mentioned in the prompt.
    ///   - excludeTitles: Titles or franchises to exclude.
    ///   - companies: Production company names mentioned in the prompt.
    ///   - originalLanguage: The language the titles were made in, as an ISO 639-1 code.
    ///   - originCountry: The country the titles come from, as an ISO 3166-1 code.
    ///   - moodTerm: A subjective mood term.
    ///   - date: A symbolic date constraint.
    ///   - runtimeMinMinutes: A minimum runtime in minutes.
    ///   - runtimeMaxMinutes: A maximum runtime in minutes.
    ///   - minRating: A minimum average rating.
    ///   - list: The curated list requested.
    ///
    public init(
        intent: Intent,
        isInScope: Bool = true,
        mediaType: MediaType? = nil,
        title: String? = nil,
        people: [String] = [],
        crewRole: String? = nil,
        genres: [String] = [],
        excludeTitles: [String] = [],
        companies: [String] = [],
        originalLanguage: String? = nil,
        originCountry: String? = nil,
        moodTerm: String? = nil,
        date: RelativeDate? = nil,
        runtimeMinMinutes: Int? = nil,
        runtimeMaxMinutes: Int? = nil,
        minRating: Double? = nil,
        list: ListKind? = nil
    ) {
        self.intent = intent
        self.isInScope = isInScope
        self.mediaType = mediaType
        self.title = title
        self.people = people
        self.crewRole = crewRole
        self.genres = genres
        self.excludeTitles = excludeTitles
        self.companies = companies
        self.originalLanguage = originalLanguage
        self.originCountry = originCountry
        self.moodTerm = moodTerm
        self.date = date
        self.runtimeMinMinutes = runtimeMinMinutes
        self.runtimeMaxMinutes = runtimeMaxMinutes
        self.minRating = minRating
        self.list = list
    }

}
