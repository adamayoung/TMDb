//
//  GenreLexicon.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A mapping from English genre names to TMDb's stable genre identifiers.
///
/// TMDb translates the names in its genre lists into the client's language, and
/// its TV genres differ from its movie genres. ``MoodLexicon`` and the language
/// model name genres in English, so matching those names against the fetched list
/// alone loses the genre for TV and for non-English clients.
///
enum GenreLexicon {

    private static let movieGenreIDs: [String: Genre.ID] = [
        "action": 28,
        "adventure": 12,
        "animation": 16,
        "comedy": 35,
        "crime": 80,
        "documentary": 99,
        "drama": 18,
        "family": 10751,
        "fantasy": 14,
        "history": 36,
        "horror": 27,
        "music": 10402,
        "mystery": 9648,
        "romance": 10749,
        "sci fi": 878,
        "science fiction": 878,
        "scifi": 878,
        "thriller": 53,
        "tv movie": 10770,
        "war": 10752,
        "western": 37
    ]

    /// Movie genres that TMDb combines for TV map to the combined genre. Those
    /// with no TV equivalent, such as horror, are deliberately absent.
    private static let tvSeriesGenreIDs: [String: Genre.ID] = [
        "action": 10759,
        "action & adventure": 10759,
        "adventure": 10759,
        "animation": 16,
        "comedy": 35,
        "crime": 80,
        "documentary": 99,
        "drama": 18,
        "family": 10751,
        "fantasy": 10765,
        "kids": 10762,
        "mystery": 9648,
        "news": 10763,
        "reality": 10764,
        "sci fi": 10765,
        "sci fi & fantasy": 10765,
        "science fiction": 10765,
        "scifi": 10765,
        "soap": 10766,
        "talk": 10767,
        "war": 10768,
        "war & politics": 10768,
        "western": 37
    ]

    ///
    /// Returns the TMDb genre identifier for an English genre name.
    ///
    /// - Parameters:
    ///   - name: The genre name, matched ignoring case and hyphens.
    ///   - mediaType: The media type being searched. Anything other than TV uses
    ///     the movie genres.
    ///
    /// - Returns: The identifier, or `nil` if the name is not a known English
    ///   genre for the media type.
    ///
    static func genreID(for name: String, mediaType: SearchPlan.MediaType?) -> Genre.ID? {
        let key = name
            .lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return mediaType == .tv ? tvSeriesGenreIDs[key] : movieGenreIDs[key]
    }

}

// MARK: - Movie genres and TV genres

extension GenreLexicon {

    /// The movie and TV genres that mean the same. TMDb combines some for TV, and
    /// has no TV genre at all for others, such as horror.
    private static let equivalentGenres: [(movie: [Genre.ID], tv: [Genre.ID])] = [
        ([28, 12], [10759]), // Action, Adventure
        ([16], [16]), // Animation
        ([35], [35]), // Comedy
        ([80], [80]), // Crime
        ([99], [99]), // Documentary
        ([18], [18]), // Drama
        ([10751], [10751, 10762]), // Family, Kids
        ([14, 878], [10765]), // Fantasy, Science Fiction
        ([9648], [9648]), // Mystery
        ([10752], [10768]), // War, War & Politics
        ([37], [37]) // Western
    ]

    /// Translates genres to those of a media type, whichever kind they came from.
    /// Genres with no equivalent are left out.
    static func equivalents(of ids: [Genre.ID], for mediaType: SearchPlan.MediaType) -> [Genre.ID] {
        groups(of: ids).sorted().flatMap {
            mediaType == .tv ? equivalentGenres[$0].tv : equivalentGenres[$0].movie
        }
    }

    /// How many genres two titles share, counting equivalents as the same.
    static func sharedCount(_ lhs: [Genre.ID], _ rhs: [Genre.ID]) -> Int {
        groups(of: lhs).intersection(groups(of: rhs)).count
    }

    private static func groups(of ids: [Genre.ID]) -> Set<Int> {
        Set(ids.compactMap { id in
            equivalentGenres.firstIndex { $0.movie.contains(id) || $0.tv.contains(id) }
        })
    }

}
