//
//  DescribedTitle.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A title typed with words that say which one is meant: "the 1984 Dune", "the
/// original Suspiria", "the Netflix show Dark", "Fargo (TV series)".
///
/// The same words can belong to a title ("The New Mutants", "I Love the 80s"), and
/// the text alone cannot tell. So this is only a second reading, for when TMDb has no
/// title of the name as typed.
///
struct DescribedTitle: Equatable {

    /// Which of several releases of the same name is meant.
    enum Release {
        case earliest
        case latest
    }

    /// The title without the words that describe it.
    let title: String

    /// The kind of title, when a word such as "show" or "film" says so.
    let mediaType: SearchPlan.MediaType?

    /// The years it was released in, when the words give a year or decade.
    let years: ClosedRange<Int>?

    let release: Release?

    /// Fails when nothing describes the title, or when nothing else is there.
    init?(_ text: String) {
        var remaining = text.split(whereSeparator: \.isWhitespace).map(String.init)[...]
        var words = Words()
        while let count = words.readClosing(remaining) {
            remaining = remaining.dropLast(count)
        }
        while let count = words.readOpening(remaining) {
            remaining = remaining.dropFirst(count)
        }
        guard words.areFound else {
            return nil
        }

        // In "the Barbie movie" the article goes with "movie". TMDb finds no Barbie
        // for "the Barbie", and finds "The Office" for "office".
        if words.endWithKind, remaining.first == "the", remaining.count > 1 {
            remaining = remaining.dropFirst()
        }
        self.title = remaining.joined(separator: " ").trimmingCharacters(in: Self.trailingPunctuation)
        self.mediaType = words.mediaType
        self.years = words.years
        self.release = words.release
    }

    private static let trailingPunctuation = CharacterSet(charactersIn: " ,;:–—-")

}

// MARK: - The describing words

extension DescribedTitle {

    /// The describing words read so far.
    private struct Words {

        var areFound = false
        var endWithKind = false
        var mediaType: SearchPlan.MediaType?
        var years: ClosedRange<Int>?
        var release: Release?

        /// Reads a description at the end and returns how many words it takes up, or
        /// nil when there is none with a title before it.
        mutating func readClosing(_ words: ArraySlice<String>) -> Int? {
            guard let last = words.last else {
                return nil
            }

            var read = self
            var count = 1
            if let kind = DescribedTitle.kind(closing: words) {
                read.mediaType = mediaType ?? kind.mediaType
                read.endWithKind = true
                count = kind.count
            } else if let decade = SearchPlanLexicon.decadeStart(SearchPlanLexicon.normalize(last)) {
                read.years = years ?? decade ... decade + 9
            } else if !DescribedTitle.isLowercase(last, "again") {
                return nil
            }

            // "Fargo the series", "Batman the 60s".
            if words.dropLast(count).last.map(SearchPlanLexicon.normalize) == "the" {
                count += 1
            }
            guard DescribedTitle.isTitle(words.dropLast(count)) else {
                return nil
            }
            read.areFound = true
            self = read
            return count
        }

        /// Reads a description at the start, as ``readClosing(_:)`` does at the end.
        mutating func readOpening(_ words: ArraySlice<String>) -> Int? {
            let hasArticle = words.first.map(SearchPlanLexicon.normalize) == "the"
            let rest = words.dropFirst(hasArticle ? 1 : 0)
            // Without "the" in front these are more often a title: "New Girl", "2001: A
            // Space Odyssey". After another description they are not.
            let mayDescribe = hasArticle || areFound
            guard let first = rest.first.map(SearchPlanLexicon.normalize) else {
                return nil
            }

            var read = self
            var count = 1
            if mayDescribe, SearchPlanLexicon.isYear(first), let year = Int(first) {
                read.years = year ... year
            } else if mayDescribe, first == "original" {
                read.release = .earliest
            } else if mayDescribe, first == "new" {
                read.release = .latest
            } else if mayDescribe, first == "remake", rest.dropFirst().first == "of" {
                read.release = .latest
                count = 2
            } else if let kind = DescribedTitle.networkKind(opening: rest)
                ?? (mayDescribe ? DescribedTitle.kind(opening: rest) : nil) {
                read.mediaType = mediaType ?? kind.mediaType
                count = kind.count
            } else {
                return nil
            }

            count += hasArticle ? 1 : 0
            guard DescribedTitle.isTitle(words.dropFirst(count)) else {
                return nil
            }
            read.areFound = true
            self = read
            return count
        }

    }

    /// Whether some words can be a title by themselves, which an article cannot.
    private static func isTitle(_ words: ArraySlice<String>) -> Bool {
        words.contains { word in
            let word = SearchPlanLexicon.normalize(word)
            return !word.isEmpty && !SearchPlanLexicon.articles.contains(word)
        }
    }

    /// Whether a word is written in small letters. A capital makes it part of the
    /// title: "Never Say Never Again", "The Truman Show".
    private static func isLowercase(_ word: String, _ expected: String) -> Bool {
        word.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation) == expected
    }

}

// MARK: - Kinds and networks

extension DescribedTitle {

    private typealias Kind = (mediaType: SearchPlan.MediaType, count: Int)

    /// Longer phrases first.
    private static let kinds: [(words: [String], mediaType: SearchPlan.MediaType)] = [
        (["tv", "series"], .tv), (["tv", "show"], .tv),
        (["television", "series"], .tv), (["television", "show"], .tv),
        (["series"], .tv), (["show"], .tv),
        (["movie"], .movie), (["film"], .movie)
    ]

    /// Longer names first.
    private static let networks = [
        ["amazon", "prime", "video"], ["amazon", "prime"], ["prime", "video"], ["amazon"],
        ["apple", "tv+"], ["apple", "tv", "plus"], ["apple", "tv"],
        ["disney+"], ["disney", "plus"], ["hbo", "max"], ["hbo"], ["netflix"], ["bbc"], ["hulu"]
    ]

    /// "tv show" is a kind however it is written, and so is "(Series)". A bare "Show"
    /// or "Movie" with a capital is part of the title.
    private static func kind(closing words: ArraySlice<String>) -> Kind? {
        let normalized = words.map(SearchPlanLexicon.normalize)
        return kinds.first { kind in
            normalized.suffix(kind.words.count).elementsEqual(kind.words)
                && (kind.words.count > 1 || words.last?.hasPrefix("(") == true
                    || words.last.map { isLowercase($0, kind.words[0]) } == true)
        }
        .map { ($0.mediaType, $0.words.count) }
    }

    private static func kind(opening words: ArraySlice<String>) -> Kind? {
        let normalized = words.map(SearchPlanLexicon.normalize)
        return kinds.first { kind in
            normalized.starts(with: kind.words)
                && (kind.words.count > 1 || words.first.map { isLowercase($0, kind.words[0]) } == true)
        }
        .map { ($0.mediaType, $0.words.count) }
    }

    /// "Netflix show", "HBO original series". A network by itself says nothing, because
    /// it may be a title or part of one.
    private static func networkKind(opening words: ArraySlice<String>) -> Kind? {
        let normalized = words.map(SearchPlanLexicon.normalize)
        guard let network = networks.first(where: normalized.starts(with:)) else {
            return nil
        }
        let isOriginal = normalized.dropFirst(network.count).first == "original"
        let count = network.count + (isOriginal ? 1 : 0)
        return kinds.first { normalized.dropFirst(count).starts(with: $0.words) }
            .map { ($0.mediaType, count + $0.words.count) }
    }

}
