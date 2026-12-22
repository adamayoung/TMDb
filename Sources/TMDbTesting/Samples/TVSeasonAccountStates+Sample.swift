//
//  TVSeasonAccountStates+Sample.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

public extension TVSeasonAccountStates {

    /// A sample `TVSeasonAccountStates` for use in tests and previews.
    static var sample: TVSeasonAccountStates {
        TVSeasonAccountStates(
            id: 3624,
            episodes: [
                Episode(id: 63056, episodeNumber: 1, rated: AccountStates.RatedValue(value: 9)),
                Episode(id: 63057, episodeNumber: 2, rated: nil)
            ]
        )
    }

}
