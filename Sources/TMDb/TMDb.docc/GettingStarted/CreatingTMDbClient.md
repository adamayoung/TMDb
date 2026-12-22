# Creating a TMDbClient

Instructions on how to setup TMDbClient.

## Overview

Create a ``TMDbClient`` to request data from TMDb.

## Creating a TMDb API Key

To create a configuration object you first need a TMDb API Key. See <doc:/CreatingTMDbAPIKey>.

## Creating TMDbClient

### Configuration with URLSession

To use `URLSession` to perform network tasks, create the ``TMDbClient``

```swift
let tmdbClient = TMDbClient(apiKey: "<your-tmdb-api-key>")
```

### Configuration with default language and country

Use ``TMDbConfiguration`` to set default language and country values that will
be applied to API requests when explicit values are not provided.

```swift
let configuration = TMDbConfiguration(
    defaultLanguage: "es-ES",
    defaultCountry: "ES"
)

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: configuration
)
```

Alternatively, use ``TMDbConfiguration/system`` to automatically use the
system's current locale settings.

```swift
let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: .system
)
```

``TMDbConfiguration/system`` is the default for every `TMDbClient` initializer.
On a server, pass explicit values instead: the process locale describes the
host, not the person a request is for, and a Linux container often has no
locale configured at all. When the locale's language is undetermined (`und`),
``TMDbConfiguration/system`` sends no default language rather than a
meaningless one.

### Configuration with custom HTTP Client

TMDb can be configured with your own adapter to perform network tasks. It allows
you to use an HTTP client library such as
[``AsyncHTTPClient``](https://github.com/swift-server/async-http-client).

The adapter should conform to ``HTTPClient``.

```swift
class MyHTTPClient: HTTPClient {
    func perform(request: HTTPRequest) async throws -> HTTPResponse {
        // Implement performing a network request.
    }
}
```

Translate the request's method with its raw value, for example
`urlRequest.httpMethod = request.method.rawValue`. New methods may be added to
``HTTPRequest/Method`` in a minor release, so don't `switch` over it
exhaustively.

Then create `TMDbClient` using the adapter.

```swift
let customHTTPClient = MyHTTPClient()

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    httpClient: customHTTPClient
)
```

### Configuration with Automatic Retry

Enable automatic retry with exponential backoff for transient errors
such as rate limiting (HTTP 429) and server errors (HTTP 5xx):

```swift
let configuration = TMDbConfiguration(
    retry: .default  // 3 retries, exponential backoff
)

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: configuration
)
```

Customise the retry behaviour:

```swift
let retryConfig = RetryConfiguration(
    maxRetries: 5,
    initialDelay: .seconds(2),
    maxDelay: .seconds(60),
    retryableErrors: .rateLimit  // Only retry rate limit errors
)

let configuration = TMDbConfiguration(retry: retryConfig)

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: configuration
)
```

### Configuration with Response Caching

On Apple platforms the default client already caches responses on disk via
`URLCache`, so repeated requests are served without hitting the network. You can
additionally enable an in-memory cache to reduce redundant requests. Successful
GET responses with a JSON body are cached automatically. User-specific requests
(with session IDs) and requests that create a request token or guest session
bypass the cache, and any successful POST, PUT or DELETE — or a
state-changing GET such as clearing a list — invalidates the entire cache,
including reads that were already in flight. See <doc:CachingResponses> for the
full picture, including how to tune or disable the on-disk cache.

```swift
let configuration = TMDbConfiguration(
    cache: .default  // 1-hour TTL, 100 entries
)

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: configuration
)
```

Customise the cache behaviour:

```swift
let cacheConfig = CacheConfiguration(
    defaultTTL: .seconds(1800),    // 30-minute TTL
    maximumEntryCount: 200
)

let configuration = TMDbConfiguration(cache: cacheConfig)

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: configuration
)
```

Combine with automatic retry:

```swift
let configuration = TMDbConfiguration(
    retry: .default,
    cache: .default
)

let tmdbClient = TMDbClient(
    apiKey: "<your-tmdb-api-key>",
    configuration: configuration
)
```

Retry and caching change how and when errors reach your code — see
<doc:HandlingErrors> for the details.

## Using TMDbClient

Once created, your instance of ``TMDbClient`` can be used to interact with the
TMDb API.

e.g. To discover movies and fetch details on a specific movie

```swift
let tmdbClient = TMDbClient(apiKey: "<your-tmdb-api-key>")

let moviesToDiscover = try await tmdbClient.discover.movies().results
let fightClub = try await tmdbClient.movies.details(forMovie: 550)
```

## See Also

- <doc:HandlingErrors>
