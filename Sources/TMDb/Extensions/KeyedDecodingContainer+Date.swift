//
//  KeyedDecodingContainer+Date.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Dates whose TMDb format the decoder's own date strategy does not handle, so
/// the model parses the string itself.
///
/// TMDb always sends a string. A model saved by the caller does not have to be
/// one: a stock `JSONEncoder` writes a date as a number. A value that is not a
/// string is therefore left to the decoder's date strategy, which is the
/// counterpart of whatever wrote it (#559). The library's own decoders still
/// reject a number, because their strategies only read strings.
///
extension KeyedDecodingContainer {

    ///
    /// Decodes a `Date` value for the given key, parsing it when it is a string.
    ///
    /// - Parameters:
    ///   - key: The key to decode the date for.
    ///   - parse: Parses TMDb's string format.
    ///
    /// - Returns: The decoded `Date`.
    ///
    /// - Throws: `DecodingError` if the value is absent, `null` or not a date,
    ///   or whatever `parse` throws.
    ///
    func decodeDate(
        forKey key: Key,
        parsing parse: (String) throws -> Date
    ) throws -> Date {
        let string: String
        do {
            string = try decode(String.self, forKey: key)
        } catch DecodingError.typeMismatch {
            return try decode(Date.self, forKey: key)
        }

        return try parse(string)
    }

    ///
    /// Decodes a `Date` value for the given key, if present, parsing it when it
    /// is a string.
    ///
    /// - Parameters:
    ///   - key: The key to decode the date for.
    ///   - parse: Parses TMDb's string format, returning `nil` for a string that
    ///     stands for no date.
    ///
    /// - Returns: The decoded `Date`, or `nil` if the key is absent, its value is
    ///   `null`, or `parse` returns `nil`.
    ///
    /// - Throws: `DecodingError` if the value is present and not a date, or
    ///   whatever `parse` throws.
    ///
    func decodeDateIfPresent(
        forKey key: Key,
        parsing parse: (String) throws -> Date?
    ) throws -> Date? {
        let string: String?
        do {
            string = try decodeIfPresent(String.self, forKey: key)
        } catch DecodingError.typeMismatch {
            return try decode(Date.self, forKey: key)
        }

        return try string.flatMap(parse)
    }

}
