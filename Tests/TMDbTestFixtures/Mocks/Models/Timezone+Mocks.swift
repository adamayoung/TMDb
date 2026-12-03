//
//  Timezone+Mocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

package extension Timezone {

    static func mock(
        countryCode: String = "US",
        zones: [String] = ["America/New_York", "America/Los_Angeles"]
    ) -> Timezone {
        Timezone(
            countryCode: countryCode,
            zones: zones
        )
    }

}

package extension [Timezone] {

    static var mocks: [Element] {
        [.mock(), .mock(countryCode: "GB", zones: ["Europe/London"])]
    }

}
