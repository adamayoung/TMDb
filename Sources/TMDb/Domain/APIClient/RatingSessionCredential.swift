//
//  RatingSessionCredential.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// The session a rating request is made on behalf of.
///
/// TMDb's rating endpoints (`POST`/`DELETE` on `/movie/{id}/rating`,
/// `/tv/{id}/rating` and `/tv/{id}/season/{s}/episode/{e}/rating`) accept either
/// a user's `session_id` or a guest's `guest_session_id`, never both.
///
enum RatingSessionCredential: Equatable {

    case user(sessionID: String)
    case guest(guestSessionID: String)

    var queryItems: APIRequestQueryItems {
        var queryItems = APIRequestQueryItems()
        switch self {
        case .user(let sessionID):
            queryItems[.sessionID] = sessionID
        case .guest(let guestSessionID):
            queryItems[.guestSessionID] = guestSessionID
        }

        return queryItems
    }

}
