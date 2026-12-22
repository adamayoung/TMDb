//
//  TVSeasonAccountStates+Mocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

package extension TVSeasonAccountStates {

    static func mock(
        id: Int = 1,
        episodes: [Episode] = [
            Episode(id: 1, episodeNumber: 1, rated: AccountStates.RatedValue(value: 8.5)),
            Episode(id: 2, episodeNumber: 2, rated: nil)
        ]
    ) -> TVSeasonAccountStates {
        TVSeasonAccountStates(id: id, episodes: episodes)
    }

}
