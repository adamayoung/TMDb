//
//  ClosingQuestion.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A question about a title that comes after it, as in "Jaws cast", "Inception's
/// cast" and "Jaws director".
///
/// Titles end in these words too ("Death Cast", "The Ghost Writer"), and only TMDb
/// can tell, so the plan made from this keeps the prompt for the executor to look up
/// first.
///
struct ClosingQuestion {

    let title: TitleExtractor.Extraction

    /// The crew role asked about, or `nil` when the cast is.
    let crewRole: String?

    /// The normalized words that ask the question: "cast list".
    let question: String

    var intent: SearchPlan.Intent {
        crewRole == nil ? .castOf : .crewRole
    }

    /// Reads a prompt, or returns `nil` when it does not end in a question or has no
    /// title in front of it. A phrase such as "cast of" anywhere in the prompt asks
    /// the question instead.
    init?(_ prompt: String) {
        let words = prompt.split(whereSeparator: \.isWhitespace).map(String.init)
        let normalized = words.map(SearchPlanLexicon.normalize)
        guard let question = Self.questions.first(where: { normalized.suffix($0.words.count) == $0.words[...] }),
              SearchPlanLexicon.titleLeads(in: SearchPlanLexicon.normalize(prompt)).isEmpty
        else {
            return nil
        }

        let subject = words.dropLast(question.words.count).joined(separator: " ")
        let title = TitleExtractor.extract(
            from: Self.droppingPossessive(subject), strippingLeads: [], keepingClosingDecade: true
        )
        guard Self.mayBeTitle(title.title) else {
            return nil
        }
        self.title = title
        self.crewRole = question.crewRole
        self.question = question.words.joined(separator: " ")
    }

    /// Longer phrases first. The plurals of the roles are left out: "French
    /// directors" asks for people, not for who directed a film called "French".
    private static let questions: [(words: [String], crewRole: String?)] = [
        ("full cast list", nil), ("cast list", nil), ("full cast", nil), ("main cast", nil), ("voice cast", nil),
        ("cast", nil),
        ("executive producer", "Executive Producer"), ("producer", "Producer"),
        ("director", "Director"), ("writer", "Writer"), ("screenwriter", "Screenwriter"),
        ("composer", "Original Music Composer"), ("editor", "Editor"),
        ("cinematographer", "Director of Photography"), ("creator", "Creator")
    ].map { ($0.0.split(separator: " ").map(String.init), $0.1) }

    private static func droppingPossessive(_ subject: String) -> String {
        for ending in ["'s", "’s"] where subject.hasSuffix(ending) {
            return String(subject.dropLast(ending.count))
        }
        return subject
    }

}

// MARK: - Telling a title from a description

extension ClosingQuestion {

    /// Words for what is asked for rather than for one title: "horror movie director".
    private static let requestedKinds: Set = ["movie", "movies", "film", "films", "shows", "series"]

    /// What makes "director" a job or a kind of director: "music director".
    private static let descriptions: Set = [
        "best", "top", "good", "great", "new", "latest", "famous", "favorite", "favourite", "my favorite",
        "my favourite", "the best", "art", "casting", "music", "assistant", "lead", "supporting", "female", "male"
    ]

    /// Articles that come right before "cast" or "director" when no title does. Other
    /// languages use both words, as in "quién es el director".
    private static let articles = SearchPlanLexicon.articles.union([
        "el", "il", "le", "de", "del", "der", "den", "du", "nel", "mismo"
    ])

    /// How a remark about the people in a title starts: "a 90s thriller with a great
    /// cast". Titles have these words too ("Girl with a Pearl Earring"), so they count
    /// only beside a genre, mood or date.
    private static let remarks = ["with a", "with an", "with great", "with good", "by a", "by an"]

    private static let questionWords: Set = [
        "who", "who's", "whos", "whose", "what", "what's", "whats", "which", "is", "are", "was", "were"
    ]

    /// Whether what comes before the question can be a title. "Best", "horror",
    /// "who is the" and nothing at all cannot.
    private static func mayBeTitle(_ title: String) -> Bool {
        guard !SearchPlanLexicon.isMovieTitle(title) else {
            return true
        }
        let text = SearchPlanLexicon.normalize(title)
        guard !descriptions.contains(text),
              !isOrigin(title),
              SearchPlanLexicon.isSeriesTitleAfterLead(title)
              || !title.split(separator: " ").contains(where: { requestedKinds.contains(String($0)) }),
              !articles.contains(text.split(separator: " ").last.map(String.init) ?? ""),
              !(SearchPlanLexicon.hasDiscoverCue(text) && SearchPlanLexicon.contains(text, anyOf: remarks))
        else {
            return false
        }
        return !SearchPlanLexicon.droppingGenresAndMoods(text).split(separator: " ").map(String.init).allSatisfy {
            questionWords.contains($0) || SearchPlanLexicon.articles.contains($0)
                || kindWords.contains($0) || SearchPlanLexicon.isDecade($0)
        }
    }

    private static let kindWords: Set = ["film", "movie", "tv", "series", "show"]

    /// Whether a title says only where the people or titles asked for come from:
    /// "French", "a famous Korean", "British tv series". "The American" is a film.
    private static func isOrigin(_ title: String) -> Bool {
        let words = SearchPlanLexicon.normalize(TitleExtractor.droppingArticleBeforeRequest(title))
            .split(separator: " ").map(String.init)
            .drop { ["a", "an"].contains($0) || descriptions.contains($0) || TitleExtractor.requestWords.contains($0) }
            .filter { !kindWords.contains($0) }
        return SearchPlanLexicon.origin(words.joined(separator: " ")) != nil
    }

}
