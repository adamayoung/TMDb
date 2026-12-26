//
//  KeyedDecodingContainer+GenreIDs.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension KeyedDecodingContainer {

    ///
    /// Decodes a list of genre identifiers for the given key, treating a missing list as
    /// an empty one.
    ///
    /// TMDb omits `genre_ids` from a person's credit on a movie it has since deleted, and
    /// from collections mixed into movie search results. One such row must not fail the
    /// whole response (#639).
    ///
    /// - Parameter key: The key to decode the genre identifiers for.
    ///
    /// - Returns: The genre identifiers, or an empty array if the key is absent or its
    /// value is `null`.
    ///
    /// - Throws: `DecodingError` if the value is present and is not a list of genre
    /// identifiers.
    ///
    func decodeGenreIDs(forKey key: Key) throws -> [Genre.ID] {
        try decodeIfPresent([Genre.ID].self, forKey: key) ?? []
    }

}
