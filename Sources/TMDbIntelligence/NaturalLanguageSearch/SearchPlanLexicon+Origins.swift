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

    /// The origin that some words begin with, and the rest of them: "Korean Netflix".
    static func splittingOrigin(_ words: String) -> (origin: Origin, rest: String)? {
        let parts = words.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2, let origin = origin(parts[0]) else {
            return nil
        }
        return (origin, parts[1])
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

    /// The country at the start of some normalized words, as in "movies from France",
    /// and how many of the words it has.
    static func country(_ words: ArraySlice<String>) -> (code: String, length: Int)? {
        let start = words.first == "the" ? 1 : 0
        return [2, 1].lazy.filter { $0 + start <= words.count }.compactMap { length in
            countryNames[words.dropFirst(start).prefix(length).joined(separator: " ")].map { ($0, length + start) }
        }.first
    }

    private static let countryNames = [
        "america": "US", "argentina": "AR", "australia": "AU", "austria": "AT", "belgium": "BE", "brazil": "BR",
        "britain": "GB", "canada": "CA", "chile": "CL", "china": "CN", "colombia": "CO", "cuba": "CU",
        "czechia": "CZ", "denmark": "DK", "egypt": "EG", "england": "GB", "finland": "FI", "france": "FR",
        "germany": "DE", "greece": "GR", "hong kong": "HK", "hungary": "HU", "iceland": "IS", "india": "IN",
        "indonesia": "ID", "iran": "IR", "ireland": "IE", "israel": "IL", "italy": "IT", "japan": "JP",
        "korea": "KR", "mexico": "MX", "netherlands": "NL", "new zealand": "NZ", "nigeria": "NG", "norway": "NO",
        "pakistan": "PK", "philippines": "PH", "poland": "PL", "portugal": "PT", "romania": "RO", "russia": "RU",
        "south africa": "ZA", "south korea": "KR", "spain": "ES", "sweden": "SE", "switzerland": "CH",
        "taiwan": "TW", "thailand": "TH", "turkey": "TR", "uk": "GB", "ukraine": "UA", "united kingdom": "GB",
        "united states": "US", "us": "US", "usa": "US", "vietnam": "VN"
    ]

}

extension SearchPlan {

    mutating func setOrigin(_ origin: SearchPlanLexicon.Origin?) {
        switch origin {
        case .language(let code): originalLanguage = code
        case .country(let code): originCountry = code
        case nil: break
        }
    }

}
