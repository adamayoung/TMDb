//
//  HTTPRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing an HTTP request.
///
public struct HTTPRequest: Sendable {

    ///
    /// Request's URL.
    ///
    public let url: URL

    ///
    /// HTTP method.
    ///
    public let method: HTTPRequest.Method

    ///
    /// HTTP headers.
    ///
    public let headers: [String: String]

    ///
    /// Body data.
    ///
    public let body: Data?

    ///
    /// Whether this request requires a specific user's credential, rather than
    /// the application's.
    ///
    /// A custom ``HTTPClient`` **must not cache, store or log the response to a
    /// request where this is `true`** — it is one user's private data.
    ///
    /// It is `true` for all three of TMDb's user-scoped mechanisms: a v4 user
    /// access token passed per call, a v3 `session_id`, and a guest session. It
    /// is also `true` for the requests that *issue* a user credential, such as
    /// creating a v3 request token: a stored response would hand one user's
    /// token to the next user who signs in.
    ///
    /// Where the token travels in a header, two users' requests for the same
    /// resource have *identical* URLs, so a URL-keyed cache would serve one
    /// user's data to another; where it travels in the URL the keys differ, but
    /// the response is still private and must not be written to a shared store.
    ///
    /// It cannot be inferred from the presence of an `Authorization` header
    /// alone: a client created with ``TMDbClient/init(bearerToken:configuration:)``
    /// sends one on every request, including wholly public ones, and those
    /// remain cacheable.
    ///
    public let isUserSpecific: Bool

    ///
    /// Whether a response cached earlier must not be used to answer this request.
    ///
    /// A custom ``HTTPClient`` that caches responses should fetch again when this
    /// is `true`. Unlike a request where ``isUserSpecific`` is `true`, the new
    /// response may be stored, and should replace the one cached earlier.
    ///
    /// It is `true` for the request ``ImageService/refresh()`` makes.
    ///
    public let ignoresCachedResponse: Bool

    ///
    /// Create an HTTP request object.
    ///
    /// - Parameters:
    ///   - url: Request's URL.
    ///   - method: HTTP method.
    ///   - headers: HTTP headers.
    ///   - body: Body data.
    ///   - isUserSpecific: Whether the request is authenticated as a specific
    ///     user. Defaults to `false`.
    ///   - ignoresCachedResponse: Whether a response cached earlier must not be
    ///     used to answer the request. Defaults to `false`.
    ///
    public init(
        url: URL,
        method: HTTPRequest.Method = .get,
        headers: [String: String] = [:],
        body: Data? = nil,
        isUserSpecific: Bool = false,
        ignoresCachedResponse: Bool = false
    ) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.isUserSpecific = isUserSpecific
        self.ignoresCachedResponse = ignoresCachedResponse
    }

}

public extension HTTPRequest {

    ///
    /// A structure representing HTTP methods.
    ///
    /// `Method` is an extensible struct rather than an enum: new methods may
    /// be added in minor releases, so do not switch over it exhaustively.
    /// Custom ``HTTPClient`` implementations should translate a method using
    /// its ``rawValue``.
    ///
    /// Use ``init(rawValue:)`` to construct a method the library does not
    /// name yet, such as `PATCH`.
    ///
    struct Method: RawRepresentable, Sendable, Equatable, Hashable, CustomStringConvertible {

        ///
        /// The method's raw value, for example `"GET"`.
        ///
        public let rawValue: String

        ///
        /// Create a method from its raw value.
        ///
        /// The value is sent as given. HTTP methods are case-sensitive, so
        /// `"get"` is not ``get``.
        ///
        /// - Parameter rawValue: The method token, for example `"PATCH"`.
        ///
        public init(rawValue: String) {
            self.rawValue = rawValue
        }

        ///
        /// HTTP GET method.
        ///
        public static let get = Method(rawValue: "GET")

        ///
        /// HTTP POST method.
        ///
        public static let post = Method(rawValue: "POST")

        ///
        /// HTTP DELETE method.
        ///
        public static let delete = Method(rawValue: "DELETE")

        ///
        /// HTTP PUT method.
        ///
        public static let put = Method(rawValue: "PUT")

        ///
        /// A textual representation of the method, equal to its ``rawValue``.
        ///
        public var description: String {
            rawValue
        }

    }

}
