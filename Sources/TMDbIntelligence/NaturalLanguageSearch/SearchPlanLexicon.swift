//
//  SearchPlanLexicon.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Deterministic phrase vocabulary and matchers for interpreting prompts.
///
/// All matching is pure string work (no model, no network), so it is fast,
/// cross-platform, and fully testable. Phrases are matched on word boundaries.
///
enum SearchPlanLexicon {

    // MARK: - Normalization

    /// Punctuation that can sit at the edge of a word without being part of it.
    static let edgePunctuation = CharacterSet(charactersIn: ".,?!;:…\"'“”‘’«»()[]{}¿¡")

    /// Lowercases, folds separators to spaces, and collapses whitespace so
    /// "Sci-Fi", "rom-com", and "top‑rated" match their phrase forms.
    ///
    /// Punctuation is removed from the edges of each word, so "movies?" matches
    /// "movies", but kept inside a word, so "who's" and "u.n.c.l.e" survive.
    static func normalize(_ prompt: String) -> String {
        let lowered = prompt.lowercased()
            .replacingOccurrences(of: "’", with: "'")
        let folded = String(lowered.map { "-_/".contains($0) ? " " : $0 })
        let collapsed = folded.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" })
        return collapsed
            .map { $0.trimmingCharacters(in: edgePunctuation) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Whole-word / whole-phrase containment (space-padded boundaries).
    static func contains(_ text: String, _ phrase: String) -> Bool {
        " \(text) ".contains(" \(phrase) ")
    }

    static func contains(_ text: String, anyOf phrases: [String]) -> Bool {
        phrases.contains { contains(text, $0) }
    }

    // MARK: - List

    private static let listKinds: [(phrases: [String], kind: SearchPlan.ListKind)] = [
        (["trending"], .trending),
        (["now playing", "in cinemas", "in theaters", "in theatres", "new releases", "out now"], .nowPlaying),
        (["upcoming", "coming soon"], .upcoming),
        (["airing today", "on tv today", "on air today"], .airingToday),
        (["top rated", "highly rated", "best rated"], .topRated),
        (["popular", "most popular"], .popular)
    ]

    static func listKind(in text: String) -> SearchPlan.ListKind? {
        listKinds.first { contains(text, anyOf: $0.phrases) }?.kind
    }

    static func mediaType(in prompt: String) -> SearchPlan.MediaType? {
        let text = droppingShowVerb(prompt)
        if contains(text, anyOf: ["actor", "actors", "actress", "actresses", "people", "directors"]) {
            return .person
        }
        if contains(text, anyOf: [
            "show", "shows", "series", "tv", "television", "sitcom", "sitcoms", "airing", "on air"
        ]) {
            return .tv
        }
        if contains(text, anyOf: ["movie", "movies", "film", "films", "cinema"]) {
            return .movie
        }
        return nil
    }

    /// Words that follow "show" when it asks to be shown something.
    private static let showVerbObjects: Set = ["me", "us", "the", "all", "who", "what", "which"]

    /// Removes "show" where it is a verb, so "show me the cast of Dune" is not
    /// taken to ask for a TV show.
    static func droppingShowVerb(_ text: String) -> String {
        let words = text.split(separator: " ")
        return words.indices
            .filter { index in
                guard words[index] == "show", index + 1 < words.count else {
                    return true
                }
                return !showVerbObjects.contains(String(words[index + 1]))
            }
            .map { words[$0] }
            .joined(separator: " ")
    }

    /// Whether a prompt about one title asks for a TV series. Such a prompt
    /// only ever separates TV from the rest, never people.
    static func asksForTVSeries(_ text: String) -> Bool {
        contains(droppingShowVerb(text), anyOf: ["show", "shows", "series", "tv", "television"])
    }

    /// Whether a list prompt also asks for something a curated list cannot do.
    ///
    /// TMDb's curated lists take no date or runtime, so "popular movies from the
    /// 90s" has to be answered another way. The trending, now-playing, upcoming and
    /// airing-today lists are already about the present, so "this year" adds
    /// nothing to them and only an explicit date counts.
    static func isFilteredList(_ text: String) -> Bool {
        guard let kind = listKind(in: text) else {
            return false
        }
        if hasRuntimeCue(text) || RuntimeRatingParser.runtimeMaxMinutes(text) != nil {
            return true
        }
        if kind == .popular || kind == .topRated {
            return hasDateCue(text)
        }
        switch RelativeDateParser.parse(text) {
        case .decade, .exactYear, .between, .lastNYears: return true
        case .thisYear, .recent, .none: return false
        }
    }

    // MARK: - Similar

    static let similarLeads = [
        "movies like", "movie like", "films like", "film like", "shows like", "show like",
        "tv shows like", "tv series like", "series like", "something like", "stuff like",
        "similar to", "in the vein of", "reminds me of", "recommendations based on"
    ]

    static func isSimilar(_ text: String) -> Bool {
        similarLeads.contains { contains(text, $0) }
    }

    // MARK: - Cast

    static let castLeads = [
        "cast of", "the cast of", "cast members of", "cast member of", "cast list for",
        "cast list of", "full cast of", "main cast of", "who is in", "who's in", "whos in",
        "actors in", "actors from", "the actors in", "stars of", "people in",
        "who appears in", "who acted in", "who played in", "who plays in", "lead actors in",
        "who starred in", "who stars in", "who was in", "who is starring in", "who's starring in",
        "who acts in", "who appeared in", "who was cast in", "which actors are in", "what actors are in",
        "actresses in"
    ]

    static func isCastOf(_ text: String) -> Bool {
        castLeads.contains { contains(text, $0) }
    }

    /// The phrases in the prompt after which a title is expected, for the
    /// cast, crew and similar intents. Empty when the prompt has none.
    static func titleLeads(in text: String) -> [String] {
        (isSimilar(text) ? similarLeads : [])
            + (isCastOf(text) ? castLeads : [])
            + (crewRoleJob(in: text).map { [$0.lead] } ?? [])
    }

    // MARK: - By person

    static let byPersonPrefixes = [
        "movies with ", "movie with ", "films with ", "film with ", "shows with ", "show with ",
        "tv shows with ", "tv series with ", "series with ",
        "movies starring ", "films starring ", "movie starring ",
        "shows starring ", "show starring ", "tv shows starring ", "tv series starring ", "series starring ",
        "movies featuring ", "films featuring ",
        "shows featuring ", "tv shows featuring ", "tv series featuring ", "series featuring ",
        "movies by ", "films by ", "movie by ", "film by ",
        "films directed by ", "movies directed by ", "films written by ", "movies written by ",
        "movies with music by ", "films with music by ", "movies scored by ", "films scored by ",
        "movies composed by ", "films composed by ",
        "starring ", "directed by ", "written by ", "featuring ", "music by ", "scored by ", "composed by "
    ]

    /// Longer phrases first so "X tv shows" trims to "X", not "X tv".
    static let byPersonSuffixes = [
        " movies", " films", " movie", " film",
        " tv shows", " tv series", " tv show", " shows", " series"
    ]

    /// Filmography questions ("what has Tom Hanks been in") — the named person is
    /// recovered by the planner's entity extraction.
    static let filmographyLeads = ["been in"]

    static func isByPerson(_ text: String) -> Bool {
        hasPersonLead(text) || endsLikePersonsWork(text)
    }

    /// Whether a phrase in the prompt says that a person's name follows or came
    /// before it: "movies with X", "what has X been in".
    static func hasPersonLead(_ text: String) -> Bool {
        byPersonPrefixes.contains { text.hasPrefix($0) } || contains(text, anyOf: filmographyLeads)
    }

    /// Whether normalized text has the "X movies" shape, where X may be a person.
    static func endsLikePersonsWork(_ text: String) -> Bool {
        // Trim a trailing date/runtime/rating clause so "Tom Hanks movies from the
        // 90s" still presents the "X movies" shape (genres are NOT trimmed, so
        // "horror movies" stays a browse query).
        let core = trimmingTrailingSlots(text)
        for suffix in byPersonSuffixes where core.hasSuffix(suffix) {
            let candidate = String(core.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces)
            if !candidate.isEmpty,
               listKind(in: candidate) == nil,
               !hasDiscoverCue(candidate) {
                return true
            }
        }
        return false
    }

    /// Whether normalized text is "movies" or "shows" and nothing else, as after
    /// the lead in "who directed movies from the 90s".
    static func isOnlyMediaWord(_ text: String) -> Bool {
        byPersonSuffixes.contains(" " + trimmingTrailingSlots(text))
    }

    static let articles: Set = ["a", "an", "the"]

    /// Whether a prompt is written like a title that ends in "Movie", such as
    /// "Bee Movie" or "The LEGO Movie", rather than like "Tom Hanks movie".
    ///
    /// The capital matters: it is what separates "Bee Movie" from "Zendaya movie".
    /// Longer names without an article ("Tom Hanks Movie") stay person queries.
    static func isMovieTitle(_ prompt: String) -> Bool {
        let words = prompt.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: edgePunctuation) }
        guard words.count >= 2, let first = words.first, let last = words.last else {
            return false
        }
        guard isCapitalizedMovieWord(last) else {
            return false
        }
        return words.count == 2 || articles.contains(first.lowercased())
    }

    /// Whether what follows a title lead ("cast of", "who directed") ends in
    /// "Movie", such as "Not Another Teen Movie" or "Bee Movie 2007".
    ///
    /// The lead already says that a title follows, so unlike ``isMovieTitle(_:)``
    /// this accepts any length. The capital still decides: "cast of the latest Tom
    /// Hanks movie" does not name a title. Nor does "the Movie" by itself.
    static func isMovieTitleAfterLead(_ title: String) -> Bool {
        let words = title.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: edgePunctuation) }
            .prefix { !isSlotStart(normalize($0)) }
        guard let last = words.last, isCapitalizedMovieWord(last) else {
            return false
        }
        return words.dropLast().contains { !articles.contains($0.lowercased()) }
    }

    private static func isCapitalizedMovieWord(_ word: String) -> Bool {
        word.first?.isUppercase == true && ["movie", "film"].contains(word.lowercased())
    }

    /// A crew role implied by a `byPerson` lead ("films directed by X" → Director),
    /// so the executor can filter the discover query by crew rather than cast.
    ///
    /// A plain "movies by X" also means the titles X made. TMDb's discover filter
    /// matches any crew job, so "Director" covers producing and writing too.
    static func crewRoleForByPerson(_ text: String) -> String? {
        if contains(text, "directed by") {
            return "Director"
        }
        if contains(text, "written by") {
            return "Writer"
        }
        if contains(text, anyOf: ["composed by", "music by", "scored by"]) {
            return "Original Music Composer"
        }
        if contains(text, anyOf: ["movies by", "movie by", "films by", "film by"]) {
            return "Director"
        }
        return nil
    }

    /// Removes a trailing date / runtime / rating clause (not genres) from a
    /// normalized string, used to recover the "X movies" shape for classification.
    ///
    /// This cuts at the first marker word whatever follows it, which suits text
    /// that names a person: names do not contain "in" or "from". Titles do, so
    /// ``TitleExtractor`` uses ``TrailingSlotClause`` instead.
    static func trimmingTrailingSlots(_ text: String) -> String {
        text.split(separator: " ").map(String.init)
            .prefix { !isSlotStart($0) }
            .joined(separator: " ")
    }

    /// Whether a normalized word can start a date / runtime / rating clause.
    static func isSlotStart(_ word: String) -> Bool {
        isDecade(word) || isYear(word) || [
            "under", "over", "rated", "from", "in", "released", "since", "before", "after", "during", "between"
        ].contains(word)
    }

    // MARK: - Genres

    /// Genre vocabulary used to detect a discover/browse cue. A prompt naming a
    /// genre is deferred to the language-model fallback (which resolves genres),
    /// so only presence is needed here, not a canonical mapping.
    static let genreTerms: [[String]] = [
        ["sci fi", "scifi", "science fiction"],
        ["rom com", "romantic comedy"],
        ["action"], ["adventure"], ["animation", "animated"], ["comedy", "comedies"],
        ["crime"], ["documentary", "documentaries", "docs"], ["drama", "dramas"],
        ["family"], ["fantasy"], ["history", "historical"], ["horror"],
        ["musical", "musicals"], ["mystery"], ["romance", "romantic"],
        ["thriller", "thrillers"], ["war"], ["western", "westerns"],
        ["superhero", "super hero", "comic book"]
    ]

    static func hasGenre(_ text: String) -> Bool {
        genreTerms.contains { contains(text, anyOf: $0) }
    }

    // MARK: - Mood

    static let moodTerms = [
        "feel good", "cozy", "cosy", "scary", "uplifting", "tearjerker", "heartwarming",
        "comfort", "comforting", "wholesome", "funny", "light hearted", "lighthearted",
        "hidden gem", "hidden gems", "underrated", "comfort watch", "chill", "relaxing",
        "mind bending", "mindbending"
    ]

    static func hasMood(_ text: String) -> Bool {
        contains(text, anyOf: moodTerms)
    }

    // MARK: - Date / runtime / rating cues

    /// A numeric decade: "90s", "1990s", "2000s".
    static func isDecade(_ word: String) -> Bool {
        word.count >= 3 && word.hasSuffix("s") && word.dropLast().allSatisfy(\.isNumber)
    }

    /// A bare four-digit year from 1900 to 2099.
    static func isYear(_ word: String) -> Bool {
        word.count == 4 && word.allSatisfy(\.isNumber) && (word.hasPrefix("19") || word.hasPrefix("20"))
    }

    static func hasDateCue(_ text: String) -> Bool {
        if contains(text, anyOf: ["decade", "recent", "this year", "last year", "classic"]) {
            return true
        }
        return text.split(separator: " ").map(String.init).contains { isDecade($0) || isYear($0) }
    }

    static func hasRuntimeCue(_ text: String) -> Bool {
        if contains(text, anyOf: ["minute", "minutes", "runtime", "feature length", "short film"]) {
            return true
        }
        if contains(text, "hour") || contains(text, "hours"), text.contains(where: \.isNumber) {
            return true
        }
        return contains(text, anyOf: ["under two hours", "over two hours", "less than"])
    }

    static func hasRatingCue(_ text: String) -> Bool {
        contains(text, anyOf: [
            "highly rated", "top rated", "well rated", "acclaimed", "critically acclaimed",
            "best rated", "high rating", "good ratings", "well reviewed"
        ])
    }

    static func hasDiscoverCue(_ text: String) -> Bool {
        hasGenre(text) || hasMood(text) || hasDateCue(text) || hasRuntimeCue(text) || hasRatingCue(text)
    }

}
