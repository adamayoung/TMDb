//
//  MediaListSummary.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing summary information about a media list.
///
/// This is returned by endpoints that provide information about which lists contain a media item.
///
public struct MediaListSummary: Identifiable, Codable, Equatable, Hashable, Sendable {

    ///
    /// List identifier.
    ///
    public let id: Int

    ///
    /// List name.
    ///
    public let name: String

    ///
    /// List description.
    ///
    public let description: String?

    ///
    /// Number of items in the list.
    ///
    public let itemCount: Int

    ///
    /// Number of users who have favorited this list.
    ///
    public let favoriteCount: Int

    ///
    /// ISO 639-1 language code of the list.
    ///
    public let languageCode: String?

    ///
    /// ISO 3166-1 country code of the list.
    ///
    public let countryCode: String?

    ///
    /// List type (e.g., "movie", "tv").
    ///
    /// Note: This field is only present in movie lists responses. TV series lists responses do not include this field.
    ///
    public let listType: String?

    ///
    /// Poster path for the list.
    ///
    public let posterPath: URL?

    ///
    /// Creates a media list summary object.
    ///
    /// - Parameters:
    ///    - id: List identifier.
    ///    - name: List name.
    ///    - description: List description.
    ///    - itemCount: Number of items in the list.
    ///    - favoriteCount: Number of users who have favorited this list.
    ///    - languageCode: ISO 639-1 language code of the list.
    ///    - countryCode: ISO 3166-1 country code of the list.
    ///    - listType: List type (e.g., "movie", "tv"). Only present in movie lists responses.
    ///    - posterPath: Poster path for the list.
    ///
    public init(
        id: Int,
        name: String,
        description: String? = nil,
        itemCount: Int,
        favoriteCount: Int,
        languageCode: String? = nil,
        countryCode: String? = nil,
        listType: String? = nil,
        posterPath: URL? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.itemCount = itemCount
        self.favoriteCount = favoriteCount
        self.languageCode = languageCode
        self.countryCode = countryCode
        self.listType = listType
        self.posterPath = posterPath
    }

}

extension MediaListSummary {

    /// `.convertFromSnakeCase` hands the decoder the camelCased key, so these raw
    /// values must be spelled that way — `iso6391`, not `iso_639_1`.
    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case itemCount
        case favoriteCount
        case languageCode = "iso6391"
        case countryCode = "iso31661"
        case listType
        case posterPath
    }

}
