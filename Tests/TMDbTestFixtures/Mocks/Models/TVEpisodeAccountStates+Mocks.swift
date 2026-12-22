//
//  TVEpisodeAccountStates+Mocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

package extension TVEpisodeAccountStates {

    static func mock(
        id: Int = 1,
        rated: AccountStates.RatedValue? = AccountStates.RatedValue(value: 8.5)
    ) -> TVEpisodeAccountStates {
        TVEpisodeAccountStates(id: id, rated: rated)
    }

}
