//
//  TVEpisode.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a TV episode.
///
public struct TVEpisode: Identifiable, Codable, Equatable, Hashable, Sendable {

    ///
    /// TV episode identifier.
    ///
    public let id: Int

    ///
    /// TV episode name.
    ///
    public let name: String

    ///
    /// TV episode number.
    ///
    public let episodeNumber: Int

    ///
    /// TV episode season number.
    ///
    public let seasonNumber: Int

    ///
    /// TV episode overview.
    ///
    public let overview: String?

    ///
    /// TV episode air date.
    ///
    /// Midnight GMT on the day TMDb reports.
    ///
    public let airDate: Date?

    ///
    /// Type of episode (e.g., "finale", "standard").
    ///
    public let episodeType: String?

    ///
    /// Episode runtime.
    ///
    /// Runtimes have whole-minute granularity; any sub-minute component is
    /// truncated to match TMDb's wire format.
    ///
    public var runtime: Duration? {
        runtimeInMinutes.map { RuntimeMinutes.duration(fromMinutes: $0) }
    }

    private let runtimeInMinutes: Int?

    ///
    /// Identifier of the parent TV series.
    ///
    public let showID: Int?

    ///
    /// TV episode production code.
    ///
    public let productionCode: String?

    ///
    /// TV episode still image path.
    ///
    /// To generate a full URL see <doc:/TMDb/GeneratingImageURLs>.
    ///
    public let stillPath: URL?

    ///
    /// TV episode crew.
    ///
    public let crew: [CrewMember]?

    ///
    /// TV episode guest cast members.
    ///
    public let guestStars: [CastMember]?

    ///
    /// Average vote score.
    ///
    public let voteAverage: Double?

    ///
    /// Number of votes.
    ///
    public let voteCount: Int?

    ///
    /// How many credits were skipped while decoding, across ``crew`` and
    /// ``guestStars``, because TMDb sent them with no person `id`.
    ///
    /// Decode telemetry, not data: it exists so tests can assert that credits are
    /// missing for a known reason rather than a regression. It is zero for a
    /// value built in code.
    /// It is not encoded, so it also resets to zero across an encode-decode round trip.
    ///
    private let droppedItems: DroppedItemCount

    ///
    /// How many credits were skipped while decoding, across crew and guest stars.
    ///
    package var droppedItemCount: Int {
        droppedItems.value
    }

    ///
    /// Creates a TV episode object.
    ///
    /// - Parameters:
    ///    - id: TV episode identifier.
    ///    - name: TV episode name.
    ///    - episodeNumber: TV episode number.
    ///    - seasonNumber: TV episode season number.
    ///    - overview: TV episode overview.
    ///    - airDate: TV episode air date.
    ///    - episodeType: Type of episode.
    ///    - runtime: Episode runtime.
    ///    - showID: Identifier of the parent TV series.
    ///    - productionCode: TV episode production code.
    ///    - stillPath: TV episode still image path.
    ///    - crew: TV episode crew.
    ///    - guestStars: TV episode guest cast members.
    ///    - voteAverage: Average vote score.
    ///    - voteCount: Number of votes.
    ///
    public init(
        id: Int,
        name: String,
        episodeNumber: Int,
        seasonNumber: Int,
        overview: String? = nil,
        airDate: Date? = nil,
        episodeType: String? = nil,
        runtime: Duration? = nil,
        showID: Int? = nil,
        productionCode: String? = nil,
        stillPath: URL? = nil,
        crew: [CrewMember]? = nil,
        guestStars: [CastMember]? = nil,
        voteAverage: Double? = nil,
        voteCount: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.episodeNumber = episodeNumber
        self.seasonNumber = seasonNumber
        self.overview = overview
        self.airDate = airDate
        self.episodeType = episodeType
        self.runtimeInMinutes = runtime.map { RuntimeMinutes.minutes(from: $0) }
        self.showID = showID
        self.productionCode = productionCode
        self.stillPath = stillPath
        self.crew = crew
        self.guestStars = guestStars
        self.voteAverage = voteAverage
        self.voteCount = voteCount
        self.droppedItems = .none
    }

}

extension TVEpisode {

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case episodeNumber
        case seasonNumber
        case overview
        case airDate
        case episodeType
        case runtimeInMinutes = "runtime"
        case showID = "showId"
        case productionCode
        case stillPath
        case crew
        case guestStars
        case voteAverage
        case voteCount
    }

    /// Creates a new instance by decoding from the given decoder.
    ///
    /// A crew or guest star credit that TMDb sends with no person `id` is skipped
    /// rather than failing the whole episode, and counted internally for tests.
    /// Every other decode failure throws.
    ///
    /// This initializer throws an error if reading from the decoder fails, or
    /// if the data read is corrupted or otherwise invalid.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: `DecodingError.typeMismatch` if the encountered encoded value is not convertible to the requested
    /// type.
    /// - Throws: `DecodingError.keyNotFound` if self does not have an entry for the given key.
    /// - Throws: `DecodingError.valueNotFound` if self has a null entry for the given key.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.id = try container.decode(Int.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.episodeNumber = try container.decode(Int.self, forKey: .episodeNumber)
        self.seasonNumber = try container.decode(Int.self, forKey: .seasonNumber)
        self.overview = try container.decodeIfPresent(String.self, forKey: .overview)
        self.airDate = try container.decodeNonEmptyDateIfPresent(forKey: .airDate)
        self.episodeType = try container.decodeIfPresent(String.self, forKey: .episodeType)
        self.runtimeInMinutes = try container.decodeIfPresent(Int.self, forKey: .runtimeInMinutes)
        self.showID = try container.decodeIfPresent(Int.self, forKey: .showID)
        self.productionCode = try container.decodeIfPresent(String.self, forKey: .productionCode)
        self.stillPath = try container.decodeIfPresent(URL.self, forKey: .stillPath)
        let crew = try container.decodeSkippingCreditsWithoutPersonIfPresent(
            CrewMember.self, forKey: .crew
        )
        let guestStars = try container.decodeSkippingCreditsWithoutPersonIfPresent(
            CastMember.self, forKey: .guestStars
        )
        self.crew = crew.elements
        self.guestStars = guestStars.elements
        self.voteAverage = try container.decodeIfPresent(Double.self, forKey: .voteAverage)
        self.voteCount = try container.decodeIfPresent(Int.self, forKey: .voteCount)
        self.droppedItems = DroppedItemCount(crew.dropped + guestStars.dropped)
    }

}
