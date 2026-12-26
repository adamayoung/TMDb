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
/// the text alone cannot tell. So this is only for when TMDb has no title of the name
/// as typed.
///
struct DescribedTitle: Equatable {

    /// Which of several releases of the same name is meant.
    enum Release {
        case earliest
        case latest
    }

    /// The title without the words that describe it.
    fileprivate(set) var title: String

    /// The kind of title, when a word such as "show" or "film" says so.
    fileprivate(set) var mediaType: SearchPlan.MediaType?

    /// The years it was released in, when the words give a year or decade.
    fileprivate(set) var years: ClosedRange<Int>?

    fileprivate(set) var release: Release?

    /// The titles some text may be, from the one that keeps the most words to the one
    /// that keeps the fewest. "New Girl tv show" is "New Girl", or else the latest
    /// "Girl". Empty when nothing describes the title.
    static func readings(of text: String) -> [DescribedTitle] {
        var reader = Reader(words: text.split(whereSeparator: \.isWhitespace).map(String.init)[...])
        var readings: [DescribedTitle] = []
        while let description = reader.nextDescription() {
            if description.mayBeInTitle, reader.hasDescription {
                readings.append(reader.reading)
            }
            reader.set(aside: description)
        }
        return reader.hasDescription ? readings + [reader.reading] : []
    }

}

// MARK: - The describing words

extension DescribedTitle {

    /// Words at one end of a title that describe it, and what they say.
    private struct Description {

        enum End {
            case start
            case end
        }

        enum Meaning {
            case kind(SearchPlan.MediaType)
            case years(ClosedRange<Int>)
            case release(Release)
            case nothing
        }

        let end: End
        let count: Int
        let meanings: [Meaning]

        /// Whether titles often have such a word of their own: "New Girl", "Never Say
        /// Never Again". A kind or network beside a title hardly ever is.
        var mayBeInTitle = true

        /// Whether a "the" in front of the title goes with these words, as in "the
        /// Barbie movie". TMDb finds no Barbie for "the Barbie", and does find "The
        /// Office" for "office".
        var ownsLeadingArticle = false

    }

    /// Sets aside the descriptions of a title one at a time, first those after it.
    private struct Reader {

        private var words: ArraySlice<String>
        private var described = DescribedTitle(title: "")
        private var dropsLeadingArticle = false
        private(set) var hasDescription = false

        init(words: ArraySlice<String>) {
            self.words = words
        }

        var reading: DescribedTitle {
            var reading = described
            let title = dropsLeadingArticle && DescribedTitle.isArticle(words.first) ? words.dropFirst() : words
            reading.title = title.joined(separator: " ").trimmingCharacters(in: DescribedTitle.trailingPunctuation)
            return reading
        }

        /// The next description, unless there would be no title without it.
        func nextDescription() -> Description? {
            [
                DescribedTitle.closingDescription(of: words),
                DescribedTitle.openingDescription(of: words, afterAnother: hasDescription)
            ]
                .compactMap(\.self)
                .first { DescribedTitle.isTitle(remaining(without: $0)) }
        }

        mutating func set(aside description: Description) {
            words = remaining(without: description)
            hasDescription = true
            dropsLeadingArticle = dropsLeadingArticle || description.ownsLeadingArticle
            for meaning in description.meanings {
                switch meaning {
                case .kind(let mediaType): described.mediaType = described.mediaType ?? mediaType
                case .years(let years): described.years = described.years ?? years
                case .release(let release): described.release = described.release ?? release
                case .nothing: break
                }
            }
        }

        private func remaining(without description: Description) -> ArraySlice<String> {
            description.end == .start ? words.dropFirst(description.count) : words.dropLast(description.count)
        }

    }

    private static let trailingPunctuation = CharacterSet(charactersIn: " ,;:–—-")

    private static func isArticle(_ word: String?) -> Bool {
        word.map(SearchPlanLexicon.normalize) == "the"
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
    private static func isLowercase(_ word: String?, _ expected: String) -> Bool {
        word?.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation) == expected
    }

    private static func years(_ word: String) -> ClosedRange<Int>? {
        if SearchPlanLexicon.isYear(word), let year = Int(word) {
            return year ... year
        }
        return SearchPlanLexicon.decadeStart(word).map { $0 ... $0 + 9 }
    }

}

// MARK: - After the title

extension DescribedTitle {

    private static func closingDescription(of words: ArraySlice<String>) -> Description? {
        guard let last = words.last else {
            return nil
        }
        if let kind = closingKind(of: words) {
            return kind
        }

        // A year is left in the title, for the executor to read.
        if let decade = SearchPlanLexicon.decadeStart(SearchPlanLexicon.normalize(last)) {
            // "Batman the 60s"
            let count = isArticle(words.dropLast().last) ? 2 : 1
            return Description(end: .end, count: count, meanings: [.years(decade ... decade + 9)])
        }
        if isLowercase(last, "again") {
            return Description(end: .end, count: 1, meanings: [.nothing])
        }
        if isLowercase(last, "remake") {
            return Description(end: .end, count: 1, meanings: [.release(.latest)], ownsLeadingArticle: true)
        }
        return nil
    }

    /// "tv show", "the series", "(film)", "the original series".
    private static func closingKind(of words: ArraySlice<String>) -> Description? {
        let normalized = words.map(SearchPlanLexicon.normalize)
        // "tv show" and "series" say so however they are written, and so does
        // "(Film)". A bare "Show" or "Movie" with a capital is part of the title.
        let kind = kinds.first { kind in
            normalized.suffix(kind.words.count).elementsEqual(kind.words)
                && (kind.words.last == "series" || kind.words.count > 1
                    || words.last?.hasPrefix("(") == true || isLowercase(words.last, kind.words[0]))
        }
        guard let kind else {
            return nil
        }

        let before = normalized.dropLast(kind.words.count)
        var meanings = [Description.Meaning.kind(kind.mediaType)]
        var count = kind.words.count
        if before.suffix(2) == ["the", "original"] {
            meanings.append(.release(.earliest))
            count += 2
        } else if before.last == "the" {
            count += 1
        }
        return Description(
            end: .end,
            count: count,
            meanings: meanings,
            mayBeInTitle: false,
            ownsLeadingArticle: count == kind.words.count
        )
    }

}

// MARK: - Before the title

extension DescribedTitle {

    /// Without "the" in front, a year, "original" and "new" more often start a title:
    /// "New Girl", "2001: A Space Odyssey". After another description they need not.
    private static func openingDescription(
        of words: ArraySlice<String>,
        afterAnother isAfterAnother: Bool
    ) -> Description? {
        let articleCount = isArticle(words.first) ? 1 : 0
        let rest = words.dropFirst(articleCount)
        let normalized = rest.prefix(2).map(SearchPlanLexicon.normalize)
        guard let first = normalized.first else {
            return nil
        }
        if let kind = networkKind(opening: rest) {
            return Description(
                end: .start, count: articleCount + kind.count, meanings: [.kind(kind.mediaType)], mayBeInTitle: false
            )
        }
        guard articleCount == 1 || isAfterAnother else {
            return nil
        }

        if let years = years(first) {
            return Description(end: .start, count: articleCount + 1, meanings: [.years(years)])
        }
        if normalized == ["remake", "of"] {
            return Description(
                end: .start, count: articleCount + 2, meanings: [.release(.latest)], mayBeInTitle: false
            )
        }
        if let release = ["original": Release.earliest, "new": .latest][first] {
            return Description(end: .start, count: articleCount + 1, meanings: [.release(release)])
        }
        return kind(opening: rest).map {
            Description(
                end: .start, count: articleCount + $0.count, meanings: [.kind($0.mediaType)], mayBeInTitle: false
            )
        }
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

    private static func kind(opening words: ArraySlice<String>) -> Kind? {
        let normalized = words.map(SearchPlanLexicon.normalize)
        return kinds.first { kind in
            normalized.starts(with: kind.words)
                && (kind.words.count > 1 || isLowercase(words.first, kind.words[0]))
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

    /// Whether normalized words name a network and nothing else.
    static func isNetwork(_ words: [String]) -> Bool {
        networks.contains(words)
    }

}
