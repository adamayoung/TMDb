//
//  TVEpisodeTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct TVEpisodeTests {

    @Test("JSON decoding of TVEpisode with empty air date returns nil air date", .tags(.decoding))
    func decodeWithEmptyAirDateReturnsNilAirDate() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVEpisode.self, fromResource: "tv-episode-empty-air-date"
        )

        #expect(result.id == 63056)
        #expect(result.airDate == nil)
    }

    @Test("JSON decoding of TVEpisode", .tags(.decoding))
    func decodeReturnsTVEpisode() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVEpisode.self, fromResource: "tv-episode"
        )

        #expect(result.id == tvEpisode.id)
        #expect(result.name == tvEpisode.name)
        #expect(result.episodeNumber == tvEpisode.episodeNumber)
        #expect(result.seasonNumber == tvEpisode.seasonNumber)
        #expect(result.overview == tvEpisode.overview)
        #expect(result.airDate == tvEpisode.airDate)
        #expect(result.episodeType == tvEpisode.episodeType)
        #expect(result.runtime == tvEpisode.runtime)
        #expect(result.showID == tvEpisode.showID)
        #expect(result.productionCode == tvEpisode.productionCode)
        #expect(result.stillPath == tvEpisode.stillPath)
        #expect(result.crew == tvEpisode.crew)
        #expect(result.guestStars == tvEpisode.guestStars)
        #expect(result.voteAverage == tvEpisode.voteAverage)
        #expect(result.voteCount == tvEpisode.voteCount)
    }

    @Test("runtime is nil when absent from the response", .tags(.decoding))
    func decodeWhenRuntimeAbsentReturnsNilRuntime() throws {
        let json = Data(#"{"id": 1, "name": "Ep", "episode_number": 1, "season_number": 1}"#.utf8)

        let result = try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)

        #expect(result.runtime == nil)
    }

    @Test("encoding represents runtime as integer minutes")
    func encodeRepresentsRuntimeAsIntegerMinutes() throws {
        let episode = TVEpisode(
            id: 1, name: "Ep", episodeNumber: 1, seasonNumber: 1, runtime: .seconds(62 * 60)
        )

        let data = try JSONEncoder().encode(episode)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(json["runtime"] as? Int == 62)
    }

    @Test(
        "JSON decoding skips and counts a guest star with no person id",
        .tags(.decoding)
    )
    func decodeSkipsGuestStarWithoutPersonID() throws {
        let json = Self.episodeJSON(
            guestStars: [Self.validGuestStar, Self.guestStarWithoutPerson]
        )

        let result = try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)

        let guestStars = try #require(result.guestStars)
        #expect(guestStars.map(\.id) == [1])
        #expect(result.droppedItemCount == 1)
    }

    @Test(
        "JSON decoding skips and counts a crew member with no person id",
        .tags(.decoding)
    )
    func decodeSkipsCrewMemberWithoutPersonID() throws {
        let json = Self.episodeJSON(
            crew: [Self.validCrewMember, Self.crewMemberWithoutPerson]
        )

        let result = try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)

        let crew = try #require(result.crew)
        #expect(crew.map(\.id) == [2])
        #expect(result.droppedItemCount == 1)
    }

    @Test(
        "JSON decoding counts no dropped credits when every credit has a person",
        .tags(.decoding)
    )
    func decodeCountsNoDroppedCreditsWhenAllValid() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVEpisode.self, fromResource: "tv-episode"
        )

        #expect(result.droppedItemCount == 0)
    }

    @Test(
        "JSON decoding keeps guest stars and crew nil when absent",
        .tags(.decoding)
    )
    func decodeKeepsCreditsNilWhenAbsent() throws {
        let json = Self.episodeJSON()

        let result = try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)

        #expect(result.guestStars == nil)
        #expect(result.crew == nil)
        #expect(result.droppedItemCount == 0)
    }

    @Test("JSON decoding throws when a guest star's id is null", .tags(.decoding))
    func decodeThrowsWhenGuestStarIDIsNull() {
        let json = Self.episodeJSON(
            guestStars: [#"{"id": null, "credit_id": "c", "name": "N", "character": "C", "order": 0}"#]
        )

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)
        }
    }

    @Test(
        "JSON decoding throws when a guest star has an id but lacks another required field",
        .tags(.decoding)
    )
    func decodeThrowsWhenGuestStarWithIDLacksName() {
        let json = Self.episodeJSON(
            guestStars: [#"{"id": 1, "credit_id": "c", "character": "C", "order": 0}"#]
        )

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)
        }
    }

    @Test("JSON decoding throws when a guest star is not an object", .tags(.decoding))
    func decodeThrowsWhenGuestStarIsNotAnObject() {
        let json = Self.episodeJSON(guestStars: ["42"])

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(TVEpisode.self, from: json)
        }
    }

    /// The shape TMDb sends for a guest star whose person no longer resolves
    /// (GET /3/tv/1399/season/3, episodes[2].guest_stars[21]) — see #520.
    private static let guestStarWithoutPerson = """
    {
      "episode_count": 1,
      "person_id": "59885594c3a3681df001c22b",
      "character": "Genna",
      "credit_id": "59885594c3a3681df001c22e",
      "order": 577
    }
    """

    private static let validGuestStar = """
    {"id": 1, "credit_id": "c1", "name": "A Guest", "character": "Someone", "order": 0}
    """

    private static let crewMemberWithoutPerson = """
    {"person_id": "p", "credit_id": "c3", "job": "Director", "department": "Directing"}
    """

    private static let validCrewMember = """
    {"id": 2, "credit_id": "c2", "name": "A Director", "job": "Director", "department": "Directing"}
    """

    private static func episodeJSON(
        guestStars: [String]? = nil,
        crew: [String]? = nil
    ) -> Data {
        var fields = [#""id": 1, "name": "Ep", "episode_number": 1, "season_number": 1"#]
        if let guestStars {
            fields.append(#""guest_stars": ["# + guestStars.joined(separator: ",") + "]")
        }
        if let crew {
            fields.append(#""crew": ["# + crew.joined(separator: ",") + "]")
        }

        return Data(("{" + fields.joined(separator: ",") + "}").utf8)
    }

    private let tvEpisode = TVEpisode(
        id: 63056,
        name: "Winter Is Coming",
        episodeNumber: 1,
        seasonNumber: 1,
        overview:
        // swiftlint:disable:next line_length
        "Jon Arryn, the Hand of the King, is dead. King Robert Baratheon plans to ask his oldest friend, Eddard Stark, to take Jon's place. Across the sea, Viserys Targaryen plans to wed his sister to a nomadic warlord in exchange for an army.",
        airDate: DateFormatter.theMovieDatabase.date(from: "2011-04-17"),
        episodeType: "standard",
        runtime: .seconds(62 * 60),
        showID: 1399,
        productionCode: "101",
        stillPath: URL(string: "/wrGWeW4WKxnaeA8sxJb2T9O6ryo.jpg"),
        crew: [
            CrewMember(
                id: 44797,
                creditID: "5256c8a219c2956ff6046e77",
                name: "Tim Van Patten",
                job: "Director",
                department: "Directing",
                profilePath: URL(string: "/6b7l9YbkDHDOzOKUFNqBVaPjcgm.jpg")
            )
        ],
        guestStars: [
            CastMember(
                id: 117_642,
                creditID: "5256c8a219c2956ff6046f40",
                name: "Jason Momoa",
                character: "Khal Drogo",
                profilePath: URL(string: "/PSK6GmsVwdhqz9cd1lwzC6a7EA.jpg"),
                order: 0
            )
        ],
        voteAverage: 7.11904761904762,
        voteCount: 21
    )

}
