//
//  APIConfigurationRequest.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class APIConfigurationRequest: DecodableAPIRequest<APIConfiguration> {

    init(ignoresCachedResponse: Bool = false) {
        let path = "/configuration"

        super.init(path: path, ignoresCachedResponse: ignoresCachedResponse)
    }

}
