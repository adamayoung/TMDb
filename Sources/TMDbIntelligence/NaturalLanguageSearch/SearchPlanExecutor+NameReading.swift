//
//  SearchPlanExecutor+NameReading.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// What the name in "X movies" stands for.
enum NameReading {

    case person(PersonListItem)

    /// The titles TMDb finds for the name, or the films in a collection of the name,
    /// and whether somebody has it as well.
    case titles(TitleSearch, isAlsoPerson: Bool)

    /// Every company of the name: TMDb has Marvel as Marvel Studios, Marvel
    /// Entertainment and more, each with films of its own.
    case studio([Company.ID])

    var isPerson: Bool {
        if case .person = self {
            return true
        }
        return false
    }

    var titles: TitleSearch? {
        guard case .titles(let titles, _) = self else {
            return nil
        }
        return titles
    }

}

/// What a prompt leaves open about a name.
struct NameQuestion {

    let mediaType: SearchPlan.MediaType?

    /// Whether the name is whoever made the titles, a person or a studio: "movies by X".
    var isMaker = false

    /// The job the prompt asks for, which tells people of the same name apart.
    var crewRole: String?

    var mayBeStudio = true

    /// Whether the prompt can be answered without the name, so that a word nobody knows
    /// as one is better left out: the popular list in "popular X movies".
    var isOptional = false

    /// Whether it is one word beside a genre, which is as often a description: "dark
    /// comedies". Then only what has the word for its whole name counts.
    var isLoneWord = false

    /// Whether it stands before "movies like X". A title that only begins with the words
    /// is then no reason to leave X out.
    var isBesideTitle = false

    /// Whether only a title, series or studio that has the words for its whole name counts.
    var wholeOnly: Bool {
        isLoneWord || isBesideTitle
    }

    /// The least evidence that makes the words a name.
    var minimumEvidence: Double {
        isOptional || isLoneWord ? NameEvidence.minimumBesideListWord(for: mediaType) : 0
    }

    func accepts(_ person: PersonListItem, named name: String) -> Bool {
        if isLoneWord {
            return NameEvidence.isKnownByOneWord(person, word: name)
        }
        return !isOptional || SearchPlanExecutor.isKnownPerson(person, named: name)
    }

}

// MARK: - Weighing a name

extension SearchPlanExecutor {

    /// The best supported reading of a name. See ``NameEvidence``.
    func reading(of name: String, as question: NameQuestion) async throws -> NameReading? {
        let mediaType = question.mediaType
        async let namedPerson = person(named: name, crewRole: question.crewRole)
        async let namedTitles = question.isMaker ? TitleSearch() : searchTitles(name, mediaType: mediaType)
        let (person, titles) = try await (namedPerson, namedTitles)

        var best: (reading: NameReading, evidence: Double)?
        if let person, question.accepts(person, named: name) {
            best = (.person(person), NameEvidence.person(person, name: name, mediaType: mediaType))
        }
        let titleEvidence = NameEvidence.titles(titles, name: name, wholeOnly: question.wholeOnly)
        if let titleEvidence, titleEvidence > best?.evidence ?? -1 {
            best = (.titles(titles, isAlsoPerson: person != nil), titleEvidence)
        }
        let isDecided = best?.evidence ?? 0 >= NameEvidence.decisive
        // *Star Wars* is a title of its own, and most of its series is not called that.
        // The series of a title nobody knows says nothing about "Christmas movies".
        let isTitle = best?.reading.titles != nil
        async let namedStudio = question.mayBeStudio && !isDecided
            ? studio(named: name, mediaType: mediaType, wholeOnly: question.wholeOnly) : nil
        async let namedCollection = !question.isMaker && (isTitle || !isDecided)
            ? collection(named: name, mediaType: mediaType, wholeOnly: question.wholeOnly) : nil
        let (studio, collection) = try await (namedStudio, namedCollection)
        if let studio, studio.evidence > best?.evidence ?? 0 {
            best = (.studio(studio.ids), studio.evidence)
        }
        if let collection, collection.evidence > best?.evidence ?? 0
            || (isTitle && collection.isWhole && collection.evidence * 2 >= best?.evidence ?? 0) {
            // A collection can lack a film that has the name, such as one not out yet.
            let others = titles.movies.filter { TitleMatch(title: $0.title, query: name) != .other }
            let films = TitleSearch(movies: collection.films + others)
            best = (.titles(films, isAlsoPerson: person != nil), max(collection.evidence, best?.evidence ?? 0))
        }
        return best?.evidence ?? 0 >= question.minimumEvidence ? best?.reading : nil
    }

    /// The films of the collections with a name, best known first, and the evidence
    /// that they are what it means. TMDb has no collections of TV series.
    private func collection(
        named name: String,
        mediaType: SearchPlan.MediaType?,
        wholeOnly: Bool
    ) async throws -> (films: [MovieListItem], evidence: Double, isWhole: Bool)? {
        guard mediaType != .tv else {
            return nil
        }
        let matches = try await dataSource.searchCollections(query: name).compactMap { collection in
            NameEvidence.collectionWeight(collection, name: name).map { (id: collection.id, weight: $0) }
        }
        // TMDb has "Hercule Poirot" once for each actor. Those that only end with the
        // name have nothing to do with each other, so the first is used.
        let whole = matches.filter { $0.weight == 1 }.prefix(3)
        let chosen = whole.isEmpty && !wholeOnly ? matches.prefix(1) : whole
        guard let weight = chosen.first?.weight else {
            return nil
        }

        let films = try await films(inCollections: chosen.map(\.id))
            .filter { $0.isAdultOnly != true }
            .sorted { $0.voteCount ?? 0 > $1.voteCount ?? 0 }
        return (films, Double(films.first?.voteCount ?? 0) * weight, weight == 1)
    }

    private func films(inCollections ids: [TMDb.Collection.ID]) async throws -> [MovieListItem] {
        try await withThrowingTaskGroup(of: [MovieListItem].self) { group in
            for id in ids {
                group.addTask {
                    try await dataSource.movies(inCollection: id)
                }
            }
            return try await group.reduce(into: []) { $0 += $1 }
        }
    }

    /// The companies of a name, and the evidence that they are what it means.
    private func studio(
        named name: String,
        mediaType: SearchPlan.MediaType?,
        wholeOnly: Bool
    ) async throws -> (ids: [Company.ID], evidence: Double)? {
        // TMDb returns companies in no useful order, and "Disney" on its own does
        // not find Walt Disney Pictures.
        async let plain = dataSource.searchCompanies(query: name)
        async let pictures = dataSource.searchCompanies(query: "\(name) Pictures")
        let companies = try await dedupe(plain + pictures)
        let ids = companies.filter {
            wholeOnly ? NameEvidence.isWholeStudioName(name, of: $0.name) : TitleMatch.isPhrase(name, in: $0.name)
        }.map(\.id)
        guard !ids.isEmpty else {
            return nil
        }

        let voteCounts: [Int?] = if mediaType == .tv {
            try await dataSource.discoverTVSeries(
                filter: DiscoverTVSeriesFilter(companies: ids, includeAdult: false, companiesJoin: .or),
                sortedBy: .voteCount(descending: true)
            ).map(\.voteCount)
        } else {
            try await dataSource.discoverMovies(
                filter: DiscoverMovieFilter(companies: ids, includeAdult: false, companiesJoin: .or),
                sortedBy: .voteCount(descending: true)
            ).map(\.voteCount)
        }
        return NameEvidence.studio(voteCounts: voteCounts).map { (ids, $0) }
    }

}
