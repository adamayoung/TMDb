//
//  TitleRequest+Plan.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension TitleRequest {

    /// The plan that asks for every part of the prompt, or `nil` when it asks for
    /// nothing in particular ("good movies").
    var plan: SearchPlan? {
        guard hasSubject || hasFilter || hasQuality || list != nil else {
            return nil
        }
        if let kind = plainList {
            return SearchPlan(
                intent: .list,
                mediaType: asksForSeries ? .tv : namesMediaType ? .movie : nil,
                // Upcoming series come from discover, which takes a date. The curated
                // lists do not.
                date: kind == .upcoming && asksForSeries ? statedDate : nil,
                list: kind
            )
        }

        let runtime = RuntimeRatingParser.runtime(filters)
        var plan = SearchPlan(
            intent: intent,
            mediaType: mediaType,
            title: similar?.title,
            genres: genres,
            moodTerm: moodTerm,
            date: statedDate ?? impliedDate,
            runtimeMinMinutes: runtime.min,
            runtimeMaxMinutes: runtime.max,
            minRating: statedRating ?? impliedRating,
            list: hasSubject ? list : listBesideFilters
        )
        plan.titleMediaType = similar?.titleMediaType
        plan.setOrigin(origin)
        addNames(to: &plan)
        return plan
    }

    // MARK: - Names

    /// One person keeps `people` and `crewRole`, and `crew` is for those named for a job
    /// beside somebody else. TMDb cannot filter TV series by either, so there the names
    /// stay together.
    private func addNames(to plan: inout SearchPlan) {
        let credits = asksForSeries ? [] : names.compactMap(\.credit)
        let others = names.filter { asksForSeries || $0.credit == nil }.map(\.text)
        if let credit = credits.first, credits.count == 1, others.isEmpty {
            plan.people = [credit.name]
            plan.crewRole = credit.role
            plan.isCrewRoleImplied = credit.isRoleImplied
            return
        }
        plan.people = others
        plan.crew = credits
        if asksForSeries, names.count == 1, case .crew(let role) = names[0].relation {
            plan.crewRole = role
        }
    }

    // MARK: - What the prompt has

    /// Whether anything says whose, which or what kind of titles are meant, and not
    /// only when they are from or how good they are.
    private var hasSubject: Bool {
        !names.isEmpty || similar != nil || !genres.isEmpty || moodTerm != nil || origin != nil
    }

    private var hasFilter: Bool {
        statedDate != nil || !RuntimeRatingParser.runtime(filters).isEmpty
            || RuntimeRatingParser.numericRating(filters) != nil || asksForNew
    }

    private var hasQuality: Bool {
        asksForBest || statedRating != nil
    }

    private var asksForBest: Bool {
        SearchPlanLexicon.contains(filters, anyOf: Array(LabelledPrompt.bestWords))
            && !SearchPlanLexicon.contains(filters, anyOf: ["best rated", "top rated"])
    }

    /// "New releases" is a list of its own.
    private var asksForNew: Bool {
        SearchPlanLexicon.contains(filters, anyOf: Array(LabelledPrompt.newWords)) && list != .nowPlaying
    }

    /// The date without what "new" stands for.
    var statedDate: SearchPlan.RelativeDate? {
        RelativeDateParser.parse(filters)
    }

    /// The rating without what "best" stands for.
    var statedRating: Double? {
        RuntimeRatingParser.minRating(filters)
    }

    private var list: SearchPlan.ListKind? {
        SearchPlanLexicon.listKind(in: filters)
    }

    // MARK: - What the plan asks for

    private var intent: SearchPlan.Intent {
        if similar != nil {
            return .similar
        }
        if !names.isEmpty {
            return .byPerson
        }
        return moodTerm == nil ? .browse : .mood
    }

    private var mediaType: SearchPlan.MediaType? {
        if let similar {
            return namesMediaType ? similar.mediaType : similar.titleMediaType
        }
        if asksForSeries {
            return .tv
        }
        return hasSubject ? nil : .movie
    }

    /// TMDb's own list, for a prompt that asks for nothing else. Those about now take
    /// no date, and "this year" adds nothing to them.
    private var plainList: SearchPlan.ListKind? {
        guard !hasSubject, RuntimeRatingParser.runtime(filters).isEmpty,
              RuntimeRatingParser.numericRating(filters) == nil
        else {
            return nil
        }
        guard let list else {
            return asksForBest && !hasFilter ? .topRated : nil
        }
        guard hasFilter else {
            return list
        }
        let isAboutNow = list != .popular && list != .topRated
        return isAboutNow && [nil, .thisYear, .recent].contains(statedDate) ? list : nil
    }

    /// Discover sorts by popularity and has a minimum rating for "top rated", and a date
    /// takes the place of "upcoming".
    private var listBesideFilters: SearchPlan.ListKind? {
        statedDate == nil ? list.flatMap { SearchPlanLexicon.isAboutReleaseDates($0) ? $0 : nil } : nil
    }

    private var impliedDate: SearchPlan.RelativeDate? {
        let isAboutReleaseDates = list.map(SearchPlanLexicon.isAboutReleaseDates) ?? false
        return asksForNew && !isAboutReleaseDates ? .recent : nil
    }

    /// The rating "best" stands for, which is that of "best rated". Films that are not
    /// out yet have no votes.
    private var impliedRating: Double? {
        asksForBest && list != .upcoming ? 7 : nil
    }

    // MARK: - Whether every word counts

    /// Whether there is a filter for each word that asks for one. A date the parsers
    /// cannot read, as in "before last year", must not be left out quietly.
    var isUnderstood: Bool {
        // "Rated" is a number's in "rated 8" and nobody's in "highly rated".
        let words = SearchPlanLexicon.droppingRatingPhrases(filters).split(separator: " ").map(String.init)
        if statedDate == nil, words.contains(where: SearchPlanLexicon.isDateWord) {
            return false
        }
        if list == nil, words.contains(where: { ["week", "month", "day"].contains($0) }) {
            return false
        }
        let hasNumber = words.indices.contains { index in
            // "Older than 1970" is a date.
            SearchPlanLexicon.isAmountWord(words[index])
                && !(index > 0 && SearchPlanLexicon.isDateWord(words[index - 1]))
                && ![index - 1, index + 1].contains {
                    words.indices.contains($0) && LabelledPrompt.bestWords.contains(words[$0])
                }
        }
        guard hasNumber else {
            return true
        }
        if case .lastNYears = statedDate {
            return true
        }
        return !RuntimeRatingParser.runtime(filters).isEmpty || RuntimeRatingParser.numericRating(filters) != nil
    }

}

private extension TitleRequest.Name {

    /// The name as a film-maker's, or nil when the prompt does not name them for a job.
    var credit: SearchPlan.CrewCredit? {
        switch relation {
        case .any, .cast:
            return nil
        case .crew(let role):
            return .init(name: text, role: role)
        case .maker:
            // Directing is what "movies by" somebody usually means.
            var credit = SearchPlan.CrewCredit(name: text, role: "Director")
            credit.isRoleImplied = true
            return credit
        }
    }

}
