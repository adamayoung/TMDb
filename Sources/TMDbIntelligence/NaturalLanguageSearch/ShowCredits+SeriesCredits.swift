//
//  ShowCredits+SeriesCredits.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension ShowCredits {

    ///
    /// The credits for a whole TV series, from every season.
    ///
    /// The cast keeps TMDb's order, which puts the most episodes first. A crew
    /// member has one credit for each job they held, and the crew are ordered by
    /// the episodes they worked on in that job, so a series' regular directors
    /// come before those who directed one episode.
    ///
    init(_ credits: TVSeriesAggregateCredits) {
        let cast = credits.cast.enumerated().map { order, member in
            CastMember(
                id: member.id,
                creditID: member.roles.first?.creditID ?? "",
                name: member.name,
                originalName: member.originalName,
                character: member.roles.first?.character ?? "",
                knownForDepartment: member.knownForDepartment,
                gender: member.gender,
                profilePath: member.profilePath,
                popularity: member.popularity,
                order: order,
                isAdultOnly: member.isAdultOnly
            )
        }

        let jobs = credits.crew.flatMap { member in member.jobs.map { (member: member, job: $0) } }
        // The sort is stable from Swift 5 on, so equal counts keep TMDb's order.
        let crew = jobs.sorted { $0.job.episodeCount > $1.job.episodeCount }.map { member, job in
            CrewMember(
                id: member.id,
                creditID: job.creditID,
                name: member.name,
                originalName: member.originalName,
                job: job.job,
                department: member.department ?? member.knownForDepartment ?? "",
                knownForDepartment: member.knownForDepartment,
                gender: member.gender,
                profilePath: member.profilePath,
                popularity: member.popularity,
                isAdultOnly: member.isAdultOnly
            )
        }

        self.init(id: credits.id, cast: cast, crew: crew)
    }

}
