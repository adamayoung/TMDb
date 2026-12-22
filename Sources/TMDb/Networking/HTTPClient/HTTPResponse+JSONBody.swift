//
//  HTTPResponse+JSONBody.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension HTTPResponse {

    ///
    /// What a response's body looks like, judged by its first significant byte.
    ///
    enum BodyKind {

        /// There is no body, or only whitespace.
        case empty

        /// The body begins as a JSON value does.
        case json

        /// The body has content that cannot be JSON, such as an HTML page.
        case other

    }

    ///
    /// What the body looks like, without parsing it.
    ///
    /// TMDb only ever answers with JSON, so a success whose body is
    /// ``BodyKind/other`` came from something in between, for example a proxy or
    /// CDN returning an error page with a 200 status.
    ///
    /// `RetryHTTPClient` retries such a response and `CacheHTTPClient` refuses
    /// to store it. The judgement lives here so that the two cannot drift apart,
    /// and so that the cache applies it whether or not retry is enabled.
    ///
    var bodyKind: BodyKind {
        guard let firstByte = data?.first(where: { !$0.isJSONWhitespace }) else {
            return .empty
        }

        return firstByte.isJSONValueStart ? .json : .other
    }

}

private extension UInt8 {

    /// Whether the byte is JSON insignificant whitespace.
    var isJSONWhitespace: Bool {
        self == 0x20 || self == 0x09 || self == 0x0A || self == 0x0D
    }

    /// Whether the byte can legally begin a JSON value.
    var isJSONValueStart: Bool {
        switch self {
        case UInt8(ascii: "{"), UInt8(ascii: "["), UInt8(ascii: "\""),
             UInt8(ascii: "-"), UInt8(ascii: "t"), UInt8(ascii: "f"),
             UInt8(ascii: "n"), UInt8(ascii: "0") ... UInt8(ascii: "9"):
            true

        default:
            false
        }
    }

}
