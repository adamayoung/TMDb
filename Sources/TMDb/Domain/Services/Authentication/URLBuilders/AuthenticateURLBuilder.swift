//
//  AuthenticateURLBuilder.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class AuthenticateURLBuilder: AuthenticateURLBuilding {

    private let baseURL: URL

    init(baseURL: URL) {
        self.baseURL = baseURL
    }

    func authenticateURL(with requestToken: String) -> URL {
        authenticateURL(with: requestToken, redirectURL: nil)
    }

    func authenticateURL(with requestToken: String, redirectURL: URL?) -> URL {
        let url = authenticatePageURL(for: requestToken)

        guard var urlComponents = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }

        var queryItems = urlComponents.queryItems ?? []
        if let redirectURL {
            let queryItem = URLQueryItem(name: "redirect_to", value: redirectURL.absoluteString)
            queryItems.append(queryItem)
        }

        if !queryItems.isEmpty {
            urlComponents.queryItems = queryItems
        }

        return urlComponents.url ?? url
    }

}

extension AuthenticateURLBuilder {

    ///
    /// The approval page URL for a request token, without any query.
    ///
    /// The request token is caller-supplied, so it is percent-encoded as a single path
    /// segment (ADR-0008): a `/`, `?` or `#` in it cannot add path components, a query
    /// or a fragment. `appendingPathComponent(_:)` leaves `/` literal, so it is not used
    /// for the token. The string is parsed with `URL(string:)` rather than assigned to
    /// `URLComponents.percentEncodedPath`, whose setter traps on a value it considers
    /// badly encoded.
    ///
    private func authenticatePageURL(for requestToken: String) -> URL {
        let tokenSegment = requestToken.urlPathSegmentEncoded
        var base = baseURL.absoluteString
        if base.hasSuffix("/") {
            base.removeLast()
        }

        if let url = URL(string: "\(base)/authenticate/\(tokenSegment)") {
            return url
        }

        // Defensive only: `urlPathSegmentEncoded` always yields a parseable segment, so
        // this is effectively unreachable. `appendingPathComponent(_:)` re-encodes the
        // `%` here, so a token taking this path is double-encoded, but it still cannot
        // leak a separator.
        return baseURL
            .appendingPathComponent("authenticate")
            .appendingPathComponent(tokenSegment)
    }

}
