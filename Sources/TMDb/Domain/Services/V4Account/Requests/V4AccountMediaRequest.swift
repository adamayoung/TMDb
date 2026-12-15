//
//  V4AccountMediaRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A read of one of a v4 account's movie or TV series collections —
/// favourites, watchlist, ratings or recommendations.
///
/// All eight endpoints share one shape, `/account/{id}/{media}/{collection}`,
/// and differ only in their path tail and response type.
///
final class V4AccountMediaRequest<Response: Decodable>: DecodableAPIRequest<Response> {

    init(
        accountObjectID: String,
        media: V4AccountMedia,
        collection: V4AccountCollection,
        page: Int? = nil,
        sortBy: V4AccountSortBy? = nil,
        language: String? = nil,
        accessToken: String
    ) {
        // The account object id is caller-supplied and goes into a path
        // segment, where `URLComponents` does no escaping for us (ADR-0008).
        let path = "/account/\(accountObjectID.urlPathSegmentEncoded)/\(media.rawValue)/\(collection.rawValue)"
        let queryItems = APIRequestQueryItems(page: page, sortBy: sortBy, language: language)

        super.init(
            path: path,
            queryItems: queryItems,
            headers: .v4Authorization(accessToken)
        )
    }

}

///
/// The collection of a v4 account's media to read.
///
enum V4AccountCollection: String {
    case favourites = "favorites"
    case watchlist
    case rated
    case recommendations
}

///
/// The media type whose v4 account collection to read.
///
enum V4AccountMedia: String {
    case movie
    case tvSeries = "tv"
}

private extension APIRequestQueryItems {

    init(page: Int?, sortBy: V4AccountSortBy?, language: String?) {
        self.init()

        self[ifPresent: .page] = page
        self[ifPresent: .sortBy] = sortBy
        self[ifPresent: .language] = language
    }

}
