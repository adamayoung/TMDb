//
//  SearchPlanLexicon+Origins.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension SearchPlanLexicon {

    /// Where a prompt asks for titles to come from.
    enum Origin: Equatable {

        /// The language they were made in, as an ISO 639-1 code.
        case language(String)

        /// The country they come from, as an ISO 3166-1 code.
        case country(String)

    }

    /// The origin a word or two stands for, as in "French films" and "Hong Kong
    /// movies". Nil when they say anything else: "French Stewart" is a name.
    ///
    /// A nationality that is also a language is read as the language. TMDb lists
    /// every co-producing country, so films from France start with *Terminator 2*,
    /// while films in French start with *Amélie*.
    static func origin(_ words: String) -> Origin? {
        var words = normalize(words)
        // "French-language films" and "British television shows".
        for ending in [" language", " television"] where words.hasSuffix(ending) {
            words.removeLast(ending.count)
        }
        return languages[words].map(Origin.language) ?? countries[words].map(Origin.country)
    }

    /// TMDb's codes, which are ISO 639-1 apart from "cn" for Cantonese.
    private static let languages = [
        "arabic": "ar", "bengali": "bn", "bollywood": "hi", "cantonese": "cn", "chinese": "zh", "czech": "cs",
        "danish": "da", "dutch": "nl", "english": "en", "finnish": "fi", "french": "fr", "german": "de",
        "greek": "el", "hebrew": "he", "hindi": "hi", "hungarian": "hu", "icelandic": "is", "indonesian": "id",
        "italian": "it", "japanese": "ja", "kannada": "kn", "korean": "ko", "malayalam": "ml", "mandarin": "zh",
        "marathi": "mr", "norwegian": "no", "persian": "fa", "polish": "pl", "portuguese": "pt", "punjabi": "pa",
        "romanian": "ro", "russian": "ru", "serbian": "sr", "spanish": "es", "swedish": "sv", "tagalog": "tl",
        "tamil": "ta", "telugu": "te", "thai": "th", "turkish": "tr", "ukrainian": "uk", "vietnamese": "vi"
    ]

    /// New Zealand is without its "New", which is dropped with the other words that
    /// ask for the films ("new French films").
    private static let countries = [
        "american": "US", "argentine": "AR", "argentinian": "AR", "australian": "AU", "austrian": "AT",
        "belgian": "BE", "brazilian": "BR", "british": "GB", "canadian": "CA", "chilean": "CL", "colombian": "CO",
        "cuban": "CU", "egyptian": "EG", "filipino": "PH", "hong kong": "HK", "indian": "IN", "iranian": "IR",
        "irish": "IE", "israeli": "IL", "mexican": "MX", "nigerian": "NG",
        "pakistani": "PK", "south african": "ZA", "south korean": "KR", "swiss": "CH", "taiwanese": "TW",
        "zealand": "NZ"
    ]

}
