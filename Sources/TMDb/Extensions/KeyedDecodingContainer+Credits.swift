//
//  KeyedDecodingContainer+Credits.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension KeyedDecodingContainer {

    ///
    /// Decodes an optional array of credits for the given key, skipping only those
    /// credits that carry no person `id` key at all.
    ///
    /// TMDb can send a credit whose person no longer resolves: the `id` and `name`
    /// keys are missing and only an internal `person_id` remains (Game of Thrones
    /// season 3 — see #520). One such credit would otherwise fail the whole season.
    /// Skipping it matches what TMDb's own episode endpoints do with the same credit.
    ///
    /// The test is deliberately narrow — the **absence** of the `id` key. A `null` or
    /// non-integer `id`, a credit that has an `id` but lacks another required field,
    /// and an element that is not an object all still throw, so a genuine decoder
    /// regression stays loud.
    ///
    /// - Parameters:
    ///    - type: The credit type to decode.
    ///    - key: The key to decode the array for.
    ///
    /// - Returns: The decoded credits, or `nil` if the key is absent, and how many
    /// were skipped.
    ///
    /// - Throws: `DecodingError` if the value is not an array, or if any credit fails
    /// to decode for a reason other than having no person `id` key.
    ///
    func decodeSkippingCreditsWithoutPersonIfPresent<Element: Decodable>(
        _: Element.Type,
        forKey key: Key
    ) throws -> (elements: [Element]?, dropped: Int) {
        guard
            let wrapped = try decodeIfPresent(
                [PersonlessCreditTolerant<Element>].self, forKey: key
            )
        else {
            return (nil, 0)
        }

        let elements = wrapped.compactMap(\.value)

        return (elements, wrapped.count - elements.count)
    }

}

///
/// A decoding wrapper that skips a credit with no person `id` key, and only that.
///
/// Every other decode failure propagates unchanged.
///
private struct PersonlessCreditTolerant<Wrapped: Decodable>: Decodable {

    private enum PersonKeys: String, CodingKey {
        case id
    }

    let value: Wrapped?

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: PersonKeys.self)

        guard container.contains(.id) else {
            self.value = nil
            return
        }

        self.value = try Wrapped(from: decoder)
    }

}
