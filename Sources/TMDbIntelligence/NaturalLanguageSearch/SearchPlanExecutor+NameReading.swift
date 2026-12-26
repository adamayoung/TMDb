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

/// What a title search found, in TMDb's order. At most one of the two has any.
struct TitleSearch {

    var movies: [MovieListItem] = []
    var tvSeries: [TVSeriesListItem] = []

    var isEmpty: Bool {
        movies.isEmpty && tvSeries.isEmpty
    }

    /// Keeps the titles that pass a filter, or all of them when none does.
    ///
    /// - Returns: Whether any title passed.
    mutating func narrow(
        movies isMovieIncluded: (MovieListItem) -> Bool,
        tvSeries isSeriesIncluded: (TVSeriesListItem) -> Bool
    ) -> Bool {
        let narrowed = TitleSearch(
            movies: movies.filter(isMovieIncluded),
            tvSeries: tvSeries.filter(isSeriesIncluded)
        )
        guard !narrowed.isEmpty else {
            return false
        }
        self = narrowed
        return true
    }

}

extension SearchPlan {

    /// Whether the plan asks for enough to answer without the name in it: the popular
    /// list in "popular X movies", or every comedy in "X comedies".
    var isAnswerableWithoutName: Bool {
        list != nil || !genres.isEmpty || moodTerm != nil
    }

}

// MARK: - By person

extension SearchPlanExecutor {

    /// Answers "X movies", where X has the shape of a person's name but may be a
    /// title ("Rocky movies") or a studio ("Marvel movies").
    func executeByPerson(
        _ plan: SearchPlan,
        prompt: String?,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        // "popular movies from the 90s with X" says so once the list word is out.
        let request = prompt.map { ListRequest.personPrompt(in: $0) ?? $0 }
        let genreRequest = prompt.flatMap(GenreRequest.init)
        let isPersons = request.map(SearchPlanLexicon.saysNameIsPersons) == true
            || genreRequest?.saysNameIsPersons == true
        guard let name = plan.people.first, plan.crew.isEmpty, !isPersons else {
            var plan = plan
            let studio = try await takeStudio(from: &plan, isByMaker: genreRequest?.isByMaker == true)
            return try await executeDiscover(plan, reading: studio, degradations: &degradations)
        }

        let reading = try await reading(of: name, in: plan)
        guard case .titles(let titles, let isAlsoPerson) = reading else {
            var plan = plan
            if case .studio = reading {
                plan.people = []
            }
            return try await executeDiscover(plan, reading: reading, degradations: &degradations)
        }
        if !isAlsoPerson {
            degradations.append(.unresolvedPerson(name))
        }
        return try await result(for: titles, plan: plan, degradations: &degradations)
    }

    /// The studio in "animated movies by Studio Ghibli" or "Tom Hanks movies by Pixar",
    /// or nil when a person is meant. The name of a studio is removed from the plan,
    /// which leaves the people.
    private func takeStudio(from plan: inout SearchPlan, isByMaker: Bool) async throws -> NameReading? {
        let credit = plan.crew.firstIndex(where: \.isRoleImplied)
        let onlyName = isByMaker && plan.crew.isEmpty && plan.people.count == 1 ? plan.people.first : nil
        guard let name = credit.map({ plan.crew[$0].name }) ?? onlyName,
              let reading = try await reading(of: name, in: plan, mayBeStudio: true), case .studio = reading
        else {
            return nil
        }
        if let credit {
            plan.crew.remove(at: credit)
        } else {
            plan.people = []
        }
        return reading
    }

    /// The reading of a plan's only name, or nil when there is nothing to choose
    /// between: a job or a second name says that a person is meant, and a name
    /// TMDb knows in no way at all may be two people's ("Tom Hanks and Meg Ryan").
    private func reading(of name: String, in plan: SearchPlan) async throws -> NameReading? {
        guard plan.crewRole == nil, plan.people.count == 1 else {
            return nil
        }
        let mayBeStudio = plan.companies.allSatisfy { $0 == name }
        if let reading = try await reading(of: name, in: plan, mayBeStudio: mayBeStudio) {
            return reading
        }
        // "Best Batman" asks for Batman, but only once nothing is called "Best Batman".
        let core = TitleExtractor.droppingRequestWords(name)
        guard core != name, !core.isEmpty else {
            return nil
        }
        return try await reading(of: core, in: plan, mayBeStudio: mayBeStudio)
    }

    /// The best supported reading of a name. See ``NameEvidence``.
    private func reading(
        of name: String,
        in plan: SearchPlan,
        mayBeStudio: Bool
    ) async throws -> NameReading? {
        let mediaType = plan.mediaType
        let minimum = !plan.isAnswerableWithoutName ? 0 : NameEvidence.minimumBesideListWord(for: mediaType)
        async let namedPerson = person(named: name, crewRole: nil)
        async let namedTitles = searchTitles(name, mediaType: mediaType)
        let (person, titles) = try await (namedPerson, namedTitles)

        var best: (reading: NameReading, evidence: Double)?
        if let person, !plan.isAnswerableWithoutName || Self.isKnownPerson(person, named: name) {
            best = (.person(person), NameEvidence.person(person, name: name, mediaType: mediaType))
        }
        if let evidence = NameEvidence.titles(titles, name: name), evidence > best?.evidence ?? -1 {
            best = (.titles(titles, isAlsoPerson: person != nil), evidence)
        }
        let evidence = best?.evidence ?? 0
        if mayBeStudio, evidence < NameEvidence.decisive, let studio = try await studio(
            named: name,
            mediaType: mediaType
        ),
           studio.evidence > max(evidence, minimum) {
            return .studio(studio.ids)
        }
        return evidence >= minimum ? best?.reading : nil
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

// MARK: - Titles

extension SearchPlanExecutor {

    /// Searches for the kind of title a plan asks for, which is a film unless it
    /// says TV.
    func searchTitles(_ query: String, mediaType: SearchPlan.MediaType?) async throws -> TitleSearch {
        mediaType == .tv
            ? try await TitleSearch(tvSeries: dataSource.searchTVSeries(query: query))
            : try await TitleSearch(movies: dataSource.searchMovies(query: query))
    }

    /// Answers a plan with the titles a search found.
    ///
    /// The search takes no filters, so those a search result can be checked against
    /// are applied here one after another, each dropped if it would leave nothing.
    /// The date is first, as the prompt names it more precisely than the others.
    func result(
        for titles: TitleSearch,
        plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        var titles = titles
        // A search result has none of these to check.
        var isRelaxed = Self.sanitizedRuntime(plan.runtimeMaxMinutes) != nil || plan.moodTerm != nil
            || !plan.companies.isEmpty

        if let bounds = bounds(for: plan) {
            let isWithinDate = titles.narrow(
                movies: { isReleased($0.releaseDate, within: bounds) },
                tvSeries: { isReleased($0.firstAirDate, within: bounds) }
            )
            isRelaxed = isRelaxed || !isWithinDate
        }
        if let window = releaseWindow(for: plan) {
            let isAsked = titles.tvSeries.isEmpty ? { _ in true } : try await isTVSeriesAsked(for: plan)
            let hasAsked = titles.narrow(movies: { window.contains($0.releaseDate) }, tvSeries: isAsked)
            isRelaxed = isRelaxed || !hasAsked
        }
        let genreIDs = try await resolveGenres(plan.genres, mediaType: plan.mediaType, into: &degradations)
        let hasGenres = titles.narrow(
            movies: { genreIDs.allSatisfy($0.genreIDs.contains) },
            tvSeries: { genreIDs.allSatisfy($0.genreIDs.contains) }
        )
        let minRating = Self.sanitizedRating(plan.minRating) ?? 0
        let isRatedHighly = titles.narrow(
            movies: { $0.voteAverage ?? 0 >= minRating },
            tvSeries: { $0.voteAverage ?? 0 >= minRating }
        )
        if isRelaxed || !hasGenres || !isRatedHighly {
            degradations.append(.relaxedConstraints)
        }

        let movies = applyExclusions(titles.movies, plan: plan, name: \.title, into: &degradations)
        let tvSeries = applyExclusions(titles.tvSeries, plan: plan, name: \.name, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            tvSeries: cap(dedupe(tvSeries)),
            degradations: degradations
        )
    }

}
