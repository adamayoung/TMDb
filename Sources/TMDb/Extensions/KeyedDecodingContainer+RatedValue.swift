//
//  KeyedDecodingContainer+RatedValue.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension KeyedDecodingContainer {

    ///
    /// Decodes a user's rating from an account states response.
    ///
    /// TMDb sends `{"value": 8.5}` for a rated item, and `false` for an unrated one.
    ///
    /// - Parameter key: The key the rating is stored under.
    ///
    /// - Throws: `DecodingError` if the value is neither a rating nor `false`.
    ///
    /// - Returns: The rating, or `nil` if the item has not been rated.
    ///
    func decodeRatedValueIfPresent(forKey key: Key) throws -> AccountStates.RatedValue? {
        if let isRated = try? decode(Bool.self, forKey: key), !isRated {
            return nil
        }

        return try decodeIfPresent(AccountStates.RatedValue.self, forKey: key)
    }

}
