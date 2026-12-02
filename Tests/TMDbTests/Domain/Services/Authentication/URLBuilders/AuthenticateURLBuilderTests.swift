//
//  AuthenticateURLBuilderTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.authentication))
struct AuthenticateURLBuilderTests {

    var builder: AuthenticateURLBuilder!
    var baseURL: URL!

    init() {
        self.baseURL = URL(string: "https://some.domain.com")
        self.builder = AuthenticateURLBuilder(baseURL: baseURL)
    }

    @Test("authenticateURL returns URL")
    func authenticateURLReturnsURL() {
        let requestToken = "qwertyuiop"
        let expectedURL =
            baseURL
                .appendingPathComponent("authenticate")
                .appendingPathComponent(requestToken)

        let url = builder.authenticateURL(with: requestToken)

        #expect(url == expectedURL)
    }

    @Test("authenticateURL with redirect URL returns URL")
    func authenticateURLWithRedirectURLReturnsURL() throws {
        let requestToken = "qwertyuiop"
        let redirectURL = try #require(URL(string: "https://my.domain.com/auth/callback"))
        let expectedURL = try #require(
            URL(
                string:
                "https://some.domain.com/authenticate/\(requestToken)?redirect_to=\(redirectURL.absoluteString)"
            )
        )

        let url = builder.authenticateURL(with: requestToken, redirectURL: redirectURL)

        #expect(url == expectedURL)
    }

    @Test("authenticateURL percent-encodes path separators and delimiters in the request token")
    func authenticateURLPercentEncodesSeparatorsInRequestToken() {
        let requestToken = "abc/def?ghi#jkl"

        let url = builder.authenticateURL(with: requestToken)

        #expect(url.absoluteString == "https://some.domain.com/authenticate/abc%2Fdef%3Fghi%23jkl")
        #expect(url.query == nil)
        #expect(url.fragment == nil)
    }

    @Test("authenticateURL does not let a dot-segment request token add path components")
    func authenticateURLDoesNotLetDotSegmentRequestTokenAddPathComponents() {
        let requestToken = "../../account"

        let url = builder.authenticateURL(with: requestToken)

        #expect(url.absoluteString == "https://some.domain.com/authenticate/..%2F..%2Faccount")
    }

    @Test("authenticateURL with redirect URL percent-encodes separators in the request token")
    func authenticateURLWithRedirectURLPercentEncodesSeparatorsInRequestToken() throws {
        let requestToken = "abc/def?ghi"
        let redirectURL = try #require(URL(string: "https://my.domain.com/auth/callback"))

        let expectedURLString = "https://some.domain.com/authenticate/abc%2Fdef%3Fghi"
            + "?redirect_to=https://my.domain.com/auth/callback"

        let url = builder.authenticateURL(with: requestToken, redirectURL: redirectURL)

        #expect(url.absoluteString == expectedURLString)
    }

    @Test("authenticateURL keeps the base URL's path")
    func authenticateURLKeepsBaseURLPath() throws {
        let baseURL = try #require(URL(string: "https://some.domain.com/base/"))
        let builder = AuthenticateURLBuilder(baseURL: baseURL)

        let url = builder.authenticateURL(with: "qwertyuiop")

        #expect(url.absoluteString == "https://some.domain.com/base/authenticate/qwertyuiop")
    }

}
