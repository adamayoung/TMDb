//
//  HTTPRequestMethodTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.networking))
struct HTTPRequestMethodTests {

    @Test("get method should be equal to \"GET\"")
    func getMethod() {
        #expect(HTTPRequest.Method.get.rawValue == "GET")
    }

    @Test("post method should be equal to \"POST\"")
    func postMethod() {
        #expect(HTTPRequest.Method.post.rawValue == "POST")
    }

    @Test("delete method should be equal to \"DELETE\"")
    func deleteMethod() {
        #expect(HTTPRequest.Method.delete.rawValue == "DELETE")
    }

    @Test("put method should be equal to \"PUT\"")
    func putMethod() {
        #expect(HTTPRequest.Method.put.rawValue == "PUT")
    }

    @Test("a custom method keeps its raw value")
    func customMethod() {
        #expect(HTTPRequest.Method(rawValue: "PATCH").rawValue == "PATCH")
    }

    @Test("methods with the same raw value are equal")
    func methodsWithSameRawValueAreEqual() {
        #expect(HTTPRequest.Method(rawValue: "PATCH") == HTTPRequest.Method(rawValue: "PATCH"))
        #expect(HTTPRequest.Method(rawValue: "PATCH") != .get)
    }

    @Test("every method interpolates as its raw value")
    func methodDescriptions() {
        let methods: [(HTTPRequest.Method, String)] = [
            (.get, "GET"),
            (.post, "POST"),
            (.delete, "DELETE"),
            (.put, "PUT")
        ]
        for (method, expected) in methods {
            #expect(String(describing: method) == expected)
        }
    }

    @Test("methods are hashable")
    func methodsAreHashable() {
        let methods: Set<HTTPRequest.Method> = [.get, .post, .get]
        #expect(methods.count == 2)
        let counts: [HTTPRequest.Method: Int] = [.get: 1, .post: 2]
        #expect(counts[.get] == 1)
        #expect(counts[.post] == 2)
    }

    @Test("methods are raw representable")
    func methodsAreRawRepresentable() {
        func rawValue<T: RawRepresentable>(of value: T) -> T.RawValue {
            value.rawValue
        }

        #expect(rawValue(of: HTTPRequest.Method.get) == "GET")
    }

}
