//
//  TMDbFactorySessionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

@Suite(.tags(.networking))
struct TMDbFactorySessionTests {

    @Test("the default session gives up on a stalled request after 30 seconds")
    func defaultSessionRequestTimeout() {
        #expect(TMDbFactory.urlSessionConfiguration().timeoutIntervalForRequest == 30)
    }

    // swift-corelibs-foundation has no `waitsForConnectivity`.
    #if !canImport(FoundationNetworking)
        @Test("the default session fails an offline request instead of waiting for connectivity")
        func defaultSessionDoesNotWaitForConnectivity() {
            #expect(TMDbFactory.urlSessionConfiguration().waitsForConnectivity == false)
        }
    #endif

    #if canImport(FoundationNetworking)
        @Test("the default session has no URLCache on Linux, where a cancelled cache lookup can crash")
        func defaultSessionHasNoURLCacheOnLinux() {
            #expect(TMDbFactory.urlSessionConfiguration().urlCache == nil)
        }
    #endif

}
