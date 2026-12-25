//
//  SearchPlanLexicon+CrewRoles.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension SearchPlanLexicon {

    private static let composer = "Original Music Composer"

    /// When several leads match at the same place the longest is used, so "who
    /// composed the music for Dune" is not read as "who composed" a title called
    /// "the music for Dune".
    static let crewRoleLeads: [(lead: String, job: String)] = [
        ("who composed the music for", composer), ("who composed the music of", composer),
        ("who composed the score for", composer), ("who composed the score of", composer),
        ("who composed the soundtrack for", composer), ("who composed the soundtrack of", composer),
        ("who wrote the music for", composer), ("who wrote the score for", composer),
        ("who wrote the soundtrack for", composer), ("who did the music for", composer),
        ("who did the score for", composer), ("who scored", composer),
        ("composer of", composer), ("composers of", composer), ("who composed", composer),
        ("who wrote the screenplay for", "Screenwriter"), ("who wrote the screenplay of", "Screenwriter"),
        ("who wrote the script for", "Screenwriter"), ("who wrote the script of", "Screenwriter"),
        ("screenwriter of", "Screenwriter"), ("screenwriters of", "Screenwriter"),
        ("who wrote and directed", "Director"), ("who directed and wrote", "Director"),
        ("director of", "Director"), ("directors of", "Director"), ("who directed", "Director"),
        ("who made", "Director"),
        ("who wrote", "Writer"), ("writer of", "Writer"), ("writers of", "Writer"),
        ("director of photography of", "Director of Photography"),
        ("director of photography for", "Director of Photography"),
        ("director of photography on", "Director of Photography"),
        ("cinematographer of", "Director of Photography"),
        ("executive producer of", "Executive Producer"), ("executive producers of", "Executive Producer"),
        ("who executive produced", "Executive Producer"),
        ("producer of", "Producer"), ("producers of", "Producer"), ("who produced", "Producer"),
        ("editor of", "Editor"), ("editors of", "Editor"), ("who edited", "Editor")
    ]

    /// The role a prompt asks about: the lead that comes first in the prompt, not
    /// first in the table, so a title cannot change the question ("producer of
    /// Who Wrote That").
    static func crewRoleJob(in text: String) -> (lead: String, job: String)? {
        let padded = " \(text) "
        var first: (entry: (lead: String, job: String), start: String.Index)?
        for entry in crewRoleLeads {
            guard let start = padded.range(of: " \(entry.lead) ")?.lowerBound else {
                continue
            }
            let isEarlier = first.map { start < $0.start } ?? true
            let isLongerAtSamePlace = first.map { start == $0.start && entry.lead.count > $0.entry.lead.count }
                ?? false
            if isEarlier || isLongerAtSamePlace {
                first = (entry, start)
            }
        }
        return first?.entry
    }

}
