//
//  ClearListRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class ClearListRequest: DecodableAPIRequest<SuccessResult> {

    init(listID: Int, sessionID: String) {
        let path = "/list/\(listID)/clear"
        let queryItems = APIRequestQueryItems(sessionID: sessionID)

        super.init(path: path, queryItems: queryItems, method: .post)
    }

}

private extension APIRequestQueryItems {

    init(sessionID: String) {
        self.init()
        self[.sessionID] = sessionID
        // TMDb only reads the confirmation from the query, and rejects the
        // request without it.
        self[.confirm] = true
    }

}
