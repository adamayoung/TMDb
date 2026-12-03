//
//  MediaListItemStatus.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing the presence status of an item in a list.
///
public struct MediaListItemStatus: Codable, Equatable, Hashable, Sendable {

    ///
    /// List identifier.
    ///
    /// The same identifier ``ListService`` takes as `listID`.
    ///
    public let id: Int

    ///
    /// Whether the item is present in the list.
    ///
    public let isPresent: Bool

    ///
    /// Creates a media list item status object.
    ///
    /// - Parameters:
    ///    - id: List identifier.
    ///    - isPresent: Whether the item is present in the list.
    ///
    public init(id: Int, isPresent: Bool) {
        self.id = id
        self.isPresent = isPresent
    }

}

extension MediaListItemStatus {

    private enum CodingKeys: String, CodingKey {
        case id
        case isPresent = "itemPresent"
    }

    ///
    /// Creates a media list item status by decoding from the given decoder.
    ///
    /// TMDb sends the v3 list identifier here as a JSON **string** (`"id": "1"`),
    /// although every other surface — ``MediaList/id``, ``MediaListSummary/id``
    /// and the `listID` parameters of ``ListService`` — carries it as an integer.
    /// Both spellings are accepted; a string that is not a whole number throws.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: `DecodingError.dataCorrupted` if the identifier is a string that
    ///   is not a whole number, or any error reading from the decoder.
    ///
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        // `try?` also swallows a missing or null key here, but the string decode
        // below then rethrows it as `keyNotFound`/`valueNotFound`, so nothing is lost.
        if let id = try? container.decode(Int.self, forKey: .id) {
            self.id = id
        } else {
            let rawID = try container.decode(String.self, forKey: .id)
            guard let id = Int(rawID) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .id,
                    in: container,
                    debugDescription: "List identifier \"\(rawID)\" is not a whole number"
                )
            }

            self.id = id
        }

        self.isPresent = try container.decode(Bool.self, forKey: .isPresent)
    }

}
