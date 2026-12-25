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

    /// The titles TMDb finds for the name, and whether somebody has it as well.
    case titles(TitleSearch, isAlsoPerson: Bool)

    /// Every company of the name: TMDb has Marvel as Marvel Studios, Marvel
    /// Entertainment and more, each with films of its own.
    case studio([Company.ID])

    var person: PersonListItem? {
        guard case .person(let person) = self else {
            return nil
        }
        return person
    }

    var studioIDs: [Company.ID] {
        guard case .studio(let ids) = self else {
            return []
        }
        return ids
    }

}

/// What a title search found, in TMDb's order. One of the two is empty.
struct TitleSearch {

    var movies: [MovieListItem] = []
    var tvSeries: [TVSeriesListItem] = []

    var isEmpty: Bool {
        movies.isEmpty && tvSeries.isEmpty
    }

}

// MARK: - By person

extension SearchPlanExecutor {

    /// Answers "X movies", where X has the shape of a person's name but may be a
    /// title ("Rocky movies") or a studio ("Marvel movies").
    func executeByPerson(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        guard let name = plan.people.first else {
            return try await executeDiscover(plan, degradations: &degradations)
        }

        let reading = try await reading(of: name, in: plan)
        guard case .titles(let titles, let isAlsoPerson) = reading else {
            return try await executeDiscover(plan, reading: reading, degradations: &degradations)
        }
        if !isAlsoPerson {
            degradations.append(.unresolvedPerson(name))
        }
        return result(for: titles, plan: plan, degradations: &degradations)
    }

    /// The reading of a plan's only name, or nil when there is nothing to choose
    /// between: a job or a second name says that a person is meant, and a name
    /// TMDb knows in no way at all may be two people's ("Tom Hanks and Meg Ryan").
    private func reading(of name: String, in plan: SearchPlan) async throws -> NameReading? {
        guard plan.crewRole == nil, plan.people.count == 1 else {
            return nil
        }
        if let reading = try await reading(of: name, mediaType: plan.mediaType) {
            return reading
        }
        // "Best Batman" asks for Batman, but only once nothing is called "Best Batman".
        let core = TitleExtractor.droppingRequestWords(name)
        guard core != name, !core.isEmpty else {
            return nil
        }
        return try await reading(of: core, mediaType: plan.mediaType)
    }

    /// The best supported reading of a name. See ``NameEvidence``.
    private func reading(of name: String, mediaType: SearchPlan.MediaType?) async throws -> NameReading? {
        async let namedPerson = person(named: name, crewRole: nil)
        async let namedTitles = searchTitles(name, mediaType: mediaType)
        let (person, titles) = try await (namedPerson, namedTitles)

        var best: (reading: NameReading, evidence: Double)?
        if let person {
            best = (.person(person), NameEvidence.person(person, name: name, mediaType: mediaType))
        }
        if let evidence = NameEvidence.titles(titles, name: name), evidence > best?.evidence ?? -1 {
            best = (.titles(titles, isAlsoPerson: person != nil), evidence)
        }
        let evidence = best?.evidence ?? 0
        if evidence < NameEvidence.decisive, let studio = try await studio(named: name, mediaType: mediaType),
           studio.evidence > evidence {
            return .studio(studio.ids)
        }
        return best?.reading
    }

    /// The companies of a name, and the evidence that they are what it means.
    private func studio(
        named name: String,
        mediaType: SearchPlan.MediaType?
    ) async throws -> (ids: [Company.ID], evidence: Double)? {
        // TMDb returns companies in no useful order, and "Disney" on its own does
        // not find Walt Disney Pictures.
        async let plain = dataSource.searchCompanies(query: name)
        async let pictures = dataSource.searchCompanies(query: "\(name) Pictures")
        let companies = try await dedupe(plain + pictures)
        let ids = companies.filter { TitleMatch.isPhrase(name, in: $0.name) }.map(\.id)
        guard !ids.isEmpty else {
            return nil
        }

        let voteCounts: [Int?] = if mediaType == .tv {
            try await dataSource.discoverTVSeries(
                filter: DiscoverTVSeriesFilter(companies: ids, includeAdult: false, companiesJoin: .or),
                sortedBy: nil
            ).map(\.voteCount)
        } else {
            try await dataSource.discoverMovies(
                filter: DiscoverMovieFilter(companies: ids, includeAdult: false, companiesJoin: .or),
                sortedBy: nil
            ).map(\.voteCount)
        }
        return NameEvidence.studio(voteCounts: voteCounts).map { (ids, $0) }
    }

}

// MARK: - Titles

extension SearchPlanExecutor {

    /// Searches for the kind of title a plan asks for, which is a film unless it
    /// says TV.
    func searchTitles(_ query: String, mediaType: SearchPlan.MediaType?) async throws -> TitleSearch {
        mediaType == .tv
            ? try await TitleSearch(tvSeries: dataSource.searchTVSeries(query: query))
            : try await TitleSearch(movies: dataSource.searchMovies(query: query))
    }

    /// Answers a plan with the titles a search found. The date and rating are
    /// applied here, since the search takes neither, and are dropped when no title
    /// passes them. A search result has no runtime to apply.
    func result(
        for titles: TitleSearch,
        plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) -> NaturalLanguageSearchResult {
        let bounds = plan.date.map(yearBounds(for:))
        let minRating = Self.sanitizedRating(plan.minRating) ?? 0
        let matching = TitleSearch(
            movies: filterByYear(titles.movies, bounds: bounds, date: \.releaseDate)
                .filter { $0.voteAverage ?? 0 >= minRating },
            tvSeries: filterByYear(titles.tvSeries, bounds: bounds, date: \.firstAirDate)
                .filter { $0.voteAverage ?? 0 >= minRating }
        )
        if matching.isEmpty || Self.sanitizedRuntime(plan.runtimeMaxMinutes) != nil {
            degradations.append(.relaxedConstraints)
        }

        let chosen = matching.isEmpty ? titles : matching
        let movies = applyExclusions(chosen.movies, plan: plan, name: \.title, into: &degradations)
        let tvSeries = applyExclusions(chosen.tvSeries, plan: plan, name: \.name, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            tvSeries: cap(dedupe(tvSeries)),
            degradations: degradations
        )
    }

}
