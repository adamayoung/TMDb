//
//  APIRequestQueryItems+AppendedImages.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension APIRequestQueryItems {

    ///
    /// The `include_image_language` value for a details request that appends
    /// images.
    ///
    /// `language` also filters appended images, so on its own it drops every
    /// image TMDb has no language for, including most backdrops. The region is
    /// removed because few images are tagged with one, matching the dedicated
    /// image requests.
    ///
    /// - Parameter language: The request's language, such as `en` or `pt-BR`.
    ///
    /// - Returns: The language followed by `null`, or `nil` if there is no
    ///   language to filter by.
    ///
    static func appendedImageLanguages(for language: String?) -> String? {
        guard let languageCode = language?.split(separator: "-").first else {
            return nil
        }

        return "\(languageCode),null"
    }

}
