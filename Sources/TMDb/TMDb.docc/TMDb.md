# ``TMDb``

Millions of movies, TV series and people to discover. Explore now.

## Overview

![TMDb Logo.](tmdb_logo.svg)

The Movie Database (TMDB) is a community built movie and TV database. Every
piece of data has been added by their amazing community dating back to 2008.
TMDB's strong international focus and breadth of data is largely unmatched and
something they're incredibly proud of. Put simply, they live and breathe
community and that's precisely what makes them different.

Every year since 2008, the number of contributions to their database has
increased. With over 1,000,000 developers and companies using their platform,
TMDB has become a premiere source for metadata.

Along with extensive metadata for movies, TV series and people, they also offer
one of the best selections of high resolution posters and fanart. On average,
over 1,000 images are added every single day.

They're international. While they officially support 39 languages they also
have extensive regional data. Every single day TMDB is used in over 180
countries.

Their community is second to none. Between their staff and community
moderators, they're always there to help. They're passionate about making sure
your experience on TMDB is nothing short of amazing.

Trusted platform. Every single day their service is used by millions of people
while we process over 3 billion requests. They've proven for years that this is
a service that can be trusted and relied on.

For the TMDb API documentation, see
[https://developer.themoviedb.org/docs](https://developer.themoviedb.org/docs).

This product uses the TMDb API but is not endorsed or certified by TMDb.

Watch providers provided by [JustWatch](https://www.justwatch.com).

## Topics

### Getting Started

- <doc:/CreatingTMDbClient>
- <doc:/CreatingTMDbAPIKey>
- ``TMDbClient``
- ``TMDbConfiguration``
- ``TMDbError``
- ``TMDbErrorContext``
- ``TMDbStatusCode``

### How-To Guides

- <doc:/FetchingMovieAndTVDetails>
- <doc:/DiscoveringMoviesAndTVSeries>
- <doc:/SearchingForContent>
- <doc:/WorkingWithTrending>
- <doc:/UsingAutoPagination>
- <doc:/GeneratingImageURLs>
- <doc:/ManagingUserAccounts>
- <doc:/AuthenticatingWithV4>
- <doc:/HandlingErrors>
- <doc:/CachingResponses>

### Movies

- ``MovieService``
- ``Movie``
- ``MovieDetailsResponse``
- ``MovieAppendOption``
- ``AccountStates``
- ``ShowCredits``
- ``ReviewPageableList``
- ``Review``
- ``ImageCollection``
- ``VideoCollection``
- ``MovieExternalLinksCollection``
- ``MoviePageableList``
- ``DatedMoviePageableList``
- ``ReleaseDateRange``
- ``MovieListItem``
- ``MovieImageFilter``
- ``MovieVideoFilter``
- ``ImageMetadata``
- ``VideoMetadata``
- ``VideoType``
- ``VideoSize``
- ``CastMember``
- ``CrewMember``
- ``Gender``
- ``MovieReleaseDatesByCountry``
- ``ReleaseDate``
- ``ReleaseType``
- ``KeywordCollection``
- ``AlternativeTitle``
- ``AlternativeTitleCollection``
- ``Translation``
- ``TranslationCollection``
- ``MovieTranslationData``
- ``Change``
- ``ChangeItem``
- ``ChangeCollection``
- ``ChangedID``
- ``ChangedIDCollection``
- ``AnyCodable``

### TV Series

- ``TVSeriesService``
- ``TVSeries``
- ``TVSeriesDetailsResponse``
- ``TVSeriesAppendOption``
- ``TVSeriesPageableList``
- ``TVSeriesListItem``
- ``Creator``
- ``ShowCredits``
- ``TVSeriesAggregateCredits``
- ``AggregateCastMember``
- ``AggregateCrewMember``
- ``CastRole``
- ``CrewJob``
- ``ReviewPageableList``
- ``Review``
- ``ImageCollection``
- ``VideoCollection``
- ``TVSeriesExternalLinksCollection``
- ``TVSeriesImageFilter``
- ``TVSeriesVideoFilter``
- ``ContentRating``
- ``KeywordCollection``
- ``AlternativeTitleCollection``
- ``AlternativeTitle``
- ``TranslationCollection``
- ``Translation``
- ``TVSeriesTranslationData``
- ``ScreenedTheatricallyCollection``
- ``ScreenedTheatricallyResult``
- ``TVEpisodeGroupCollection``
- ``ChangeCollection``
- ``Change``
- ``ChangeItem``
- ``AnyCodable``
- ``ChangedIDCollection``
- ``ChangedID``

### TV Seasons

- ``TVSeasonService``
- ``TVSeason``
- ``TVSeasonDetailsResponse``
- ``TVSeasonAppendOption``
- ``ShowCredits``
- ``TVSeasonAggregateCredits``
- ``TVSeasonImageCollection``
- ``VideoCollection``
- ``TVSeasonExternalLinksCollection``
- ``TVSeasonImageFilter``
- ``TVSeasonVideoFilter``
- ``TranslationCollection``
- ``Translation``
- ``TVSeasonTranslationData``
- ``TVSeasonAccountStates``
- ``ShowWatchProvidersByCountry``
- ``ShowWatchProvider``
- ``Session``
- ``ChangeCollection``
- ``Change``
- ``ChangeItem``

### TV Episodes

- ``TVEpisodeService``
- ``TVEpisode``
- ``TVEpisodeDetailsResponse``
- ``TVEpisodeAppendOption``
- ``ShowCredits``
- ``TVEpisodeImageCollection``
- ``VideoCollection``
- ``TVEpisodeExternalLinksCollection``
- ``TVEpisodeImageFilter``
- ``TVEpisodeVideoFilter``
- ``TranslationCollection``
- ``Translation``
- ``TVEpisodeTranslationData``
- ``TVEpisodeAirDate``
- ``TVEpisodeAccountStates``
- ``Session``
- ``ChangeCollection``
- ``Change``
- ``ChangeItem``

### TV Episode Groups

- ``TVEpisodeGroupService``
- ``TVEpisodeGroup``
- ``TVEpisodeGroup/Group``

### People

- ``PersonService``
- ``Person``
- ``PersonDetailsResponse``
- ``PersonAppendOption``
- ``PersonCombinedCredits``
- ``PersonMovieCredits``
- ``PersonTVSeriesCredits``
- ``PersonImageCollection``
- ``Show``
- ``PersonExternalLinksCollection``
- ``PersonPageableList``
- ``PersonListItem``
- ``TaggedImage``
- ``TaggedImageMedia``
- ``TaggedImagePageableList``
- ``TranslationCollection``
- ``Translation``
- ``PersonTranslationData``
- ``ChangeCollection``
- ``Change``
- ``ChangeItem``
- ``AnyCodable``
- ``ChangedIDCollection``
- ``ChangedID``

### Discover

- ``DiscoverService``
- ``MoviePageableList``
- ``Movie``
- ``MovieSort``
- ``DiscoverMovieFilter``
- ``DiscoverMovieFilter/PrimaryReleaseYearFilter``
- ``TVSeriesPageableList``
- ``TVSeries``
- ``TVSeriesSort``
- ``DiscoverTVSeriesFilter``
- ``DiscoverFilterJoin``
- ``ReleaseType``
- ``TVSeriesStatus``
- ``TVSeriesType``

### Trending

- ``TrendingService``
- ``MoviePageableList``
- ``Movie``
- ``TVSeriesPageableList``
- ``TVSeries``
- ``PersonPageableList``
- ``Person``
- ``TrendingTimeWindowFilterType``
- ``TrendingItem``
- ``TrendingPageableList``

### Search

- ``SearchService``
- ``MediaPageableList``
- ``Media``
- ``MoviePageableList``
- ``Movie``
- ``TVSeriesPageableList``
- ``TVSeries``
- ``PersonPageableList``
- ``Person``
- ``CollectionPageableList``
- ``CollectionListItem``
- ``CompanyPageableList``
- ``ProductionCompany``
- ``KeywordPageableList``
- ``Keyword``
- ``AllMediaSearchFilter``
- ``MovieSearchFilter``
- ``TVSeriesSearchFilter``
- ``PersonSearchFilter``

### Find

- ``FindService``
- ``FindResults``
- ``ExternalSource``

### Credits

- ``CreditService``
- ``Credit``
- ``CreditType``
- ``CreditMedia``
- ``CreditMovie``
- ``CreditTVSeries``
- ``CreditPerson``
- ``ShowCastCredit``
- ``ShowCrewCredit``
- ``MovieCastCredit``
- ``MovieCrewCredit``
- ``TVSeriesCastCredit``
- ``TVSeriesCrewCredit``

### Reviews

- ``ReviewService``
- ``Review``
- ``ReviewAuthorDetails``

### Certifications

- ``CertificationService``
- ``Certification``

### Collections

- ``CollectionService``
- ``Collection``
- ``BelongsToCollection``
- ``CollectionImageCollection``
- ``CollectionListItem``
- ``CollectionTranslation``
- ``CollectionTranslationData``

### Account States

- ``AccountStates``
- ``TVSeasonAccountStates``
- ``TVEpisodeAccountStates``

### Companies

- ``CompanyService``
- ``Company``
- ``Company/Parent``
- ``CompanyAlternativeNameCollection``
- ``CompanyAlternativeName``
- ``CompanyImageCollection``

### Genres

- ``GenreService``
- ``Genre``

### Keywords

- ``KeywordService``
- ``Keyword``
- ``KeywordCollection``

### Networks

- ``NetworkService``
- ``Network``
- ``NetworkAlternativeName``
- ``NetworkLogo``

### Watch Providers

- ``WatchProviderService``
- ``WatchProvider``
- ``ShowWatchProvidersByCountry``
- ``ShowWatchProvider``
- ``Country``
- ``WatchProviderFilter``
- ``WatchMonetizationType``

### Configuration

- ``ConfigurationService``
- ``APIConfiguration``
- ``ImagesConfiguration``
- ``Country``
- ``Department``
- ``Language``
- ``Timezone``

### Image URLs

- ``ImageService``
- ``ImageSize``
- ``PosterImageProviding``
- ``BackdropImageProviding``
- ``ProfileImageProviding``
- ``LogoImageProviding``
- ``StillImageProviding``

### Account

- ``AccountService``
- ``AuthenticatedSession``
- ``AccountDetails``
- ``AccountAvatar``
- ``AccountAvatar/Gravatar``
- ``AccountAvatar/TMDb``
- ``FavouriteSort``
- ``WatchlistSort``
- ``RatedSort``
- ``MoviePageableList``
- ``Movie``
- ``TVSeriesPageableList``
- ``TVSeries``
- ``TVEpisodePageableList``
- ``TVEpisode``
- ``MediaListSummaryPageableList``
- ``MediaListSummary``

### Guest Sessions

- ``GuestSessionService``
- ``GuestSession``
- ``RatedSort``
- ``MoviePageableList``
- ``TVSeriesPageableList``
- ``TVEpisodePageableList``

### Lists

- ``ListService``
- ``MediaList``
- ``MediaListItem``
- ``MediaListItemStatus``
- ``CreateListResult``

### Authentication

- ``AuthenticationService``
- ``GuestSession``
- ``Credential``
- ``Token``
- ``Session``

### Authentication (v4)

- ``V4AuthenticationService``
- ``V4RequestToken``
- ``V4AccessToken``

### Lists (v4)

- ``V4ListService``
- ``V4List``
- ``V4ListItem``
- ``V4ListSummary``
- ``V4ListCreator``
- ``V4ListAttributes``
- ``V4ListSortBy``
- ``V4ListMediaItem``
- ``V4ListItemComment``
- ``V4CreateListResult``
- ``V4ClearListResult``
- ``V4ListItemsResult``
- ``V4ListItemResult``

### Account (v4)

- ``V4AccountService``
- ``V4AccountSortBy``
- ``V4RatedMovie``
- ``V4RatedTVSeries``
- ``V4AccountRating``

### Changes

- ``ChangesService``
- ``ChangeCollection``
- ``Change``
- ``ChangeItem``
- ``ChangedIDCollection``
- ``ChangedID``
- ``AnyCodable``

### Async Sequences

- ``PagedAsyncSequence``
- ``PagedPagesAsyncSequence``
- ``PageableListResult``

### Custom HTTP Client

- ``HTTPClient``
- ``HTTPRequest``
- ``HTTPResponse``

### Retry Configuration

- ``RetryConfiguration``
- ``RetryableErrors``

### External Links

- ``ExternalLink``
- ``IMDbLink``
- ``FacebookLink``
- ``InstagramLink``
- ``TwitterLink``
- ``TikTokLink``
- ``WikiDataLink``

### Common Types

- ``Status``
- ``ShowType``
- ``Show``
- ``SpokenLanguage``
- ``ProductionCountry``
- ``ProductionCompany``

### Cache Configuration

- ``CacheConfiguration``

### Formatting

- ``RuntimeFormatStyle``
- ``VoteAverageFormatStyle``
