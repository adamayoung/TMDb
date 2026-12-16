#!/usr/bin/env python3
"""Fail the lint when a service protocol loses — or never gets — its conformance note.

Issue #427 / ADR-0030 made conforming to a service protocol outside the
package's own testing libraries **unsupported**, so that a new TMDb endpoint can
add a protocol requirement in a minor release instead of forcing a major. A
semver carve-out like that is only legitimate while it is announced where a
conformer will see it: on the protocol itself. This script makes that a gate
rather than a comment nobody reads.

What it cannot check is the thing the policy permits — whether a requirement was
added in a minor. Nothing in the tree knows which release a commit lands in, so
"no requirement outside a major" has no mechanical form here. What *can* drift is
the announcement, so that is what is guarded. Four invariants:

  1. **The census is closed.** The set of `public protocol <Name>Service`
     declarations under the scanned roots must equal `SERVICES` exactly. A new
     service fails until it is added there — which is the moment to give it the
     note. A removed one fails too, so the coverage cannot shrink silently.
  2. **Every service carries the note**, in the `///` block directly above its
     declaration, naming the right testing library.
  3. **The note names a mock that exists**: `Mock<Name>` declared as a
     conformer in that testing library. A note pointing at nothing is a broken
     promise to the reader it is redirecting.
  4. **No other public protocol carries it.** `HTTPClient` and `ExternalLink`
     are deliberate extension points (`CreatingTMDbClient.md` tells readers to
     conform to `HTTPClient`), so the carve-out is scoped by name, never by
     pattern — a note leaking onto them would contradict documented API.

`SELF_TEST` runs the extractor over planted input on every run, so a parsing
regression cannot look identical to a clean tree (the *False green* family —
see `check-docc-curation.py` and ADR-0024).
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".")

TMDB_TESTING = "TMDbTesting"
INTELLIGENCE_TESTING = "TMDbIntelligenceTesting"

# (sources scanned, testing library holding the mocks)
LIBRARIES = (
    (ROOT / "Sources/TMDb", TMDB_TESTING),
    (ROOT / "Sources/TMDbIntelligence", INTELLIGENCE_TESTING),
)

# The 29 service protocols the carve-out covers, by name (ADR-0030), mapped to
# the testing library whose mock stands in for them.
SERVICES: dict[str, str] = {
    **{
        name: TMDB_TESTING
        for name in (
            "AccountService", "AuthenticationService", "CertificationService",
            "ChangesService", "CollectionService", "CompanyService",
            "ConfigurationService", "CreditService", "DiscoverService",
            "FindService", "GenreService", "GuestSessionService", "ImageService",
            "KeywordService", "ListService", "MovieService", "NetworkService",
            "PersonService", "ReviewService", "SearchService",
            "TVEpisodeGroupService", "TVEpisodeService", "TVSeasonService",
            "TVSeriesService", "TrendingService", "V4AccountService",
            "V4AuthenticationService", "V4ListService", "WatchProviderService",
        )
    },
    "NaturalLanguageSearchService": INTELLIGENCE_TESTING,
}
TOTAL_SERVICES = 30

PROTOCOL = re.compile(r"^public protocol (\w+)\b", re.MULTILINE)
SERVICE_NAME = re.compile(r"Service$")
NOTE = re.compile(r"Conforming to this protocol outside `(\w+)` is not\s+(?:///\s+)?supported")
MOCK_REFERENCE = re.compile(r"use `(Mock\w+)` from `(\w+)`")
MOCK_DECLARATION = re.compile(r"^public (?:final )?(?:class|actor|struct) (Mock\w+)\s*:\s*(\w+)", re.MULTILINE)


def doc_comment(text: str, offset: int) -> str:
    """Return the contiguous `///` block above the declaration at `offset`, skipping attributes."""
    lines = text[:offset].split("\n")[:-1]
    while lines and lines[-1].lstrip().startswith("@"):
        lines.pop()
    block: list[str] = []
    while lines and lines[-1].lstrip().startswith("///"):
        block.append(lines.pop())
    return "\n".join(reversed(block))


def protocols(text: str) -> list[tuple[str, str]]:
    """Every top-level public protocol in `text`, with its doc comment."""
    return [(match.group(1), doc_comment(text, match.start())) for match in PROTOCOL.finditer(text)]


def mocks(text: str) -> set[tuple[str, str]]:
    return set(MOCK_DECLARATION.findall(text))


def check(found: dict[str, tuple[str, str]], declared_mocks: dict[str, set[tuple[str, str]]]) -> list[str]:
    """`found` maps protocol name -> (library it lives in, doc comment)."""
    errors: list[str] = []

    services = {name for name in found if SERVICE_NAME.search(name)}
    missing = sorted(set(SERVICES) - services)
    extra = sorted(services - set(SERVICES))
    for name in missing:
        errors.append(f"{name}: listed in SERVICES but no `public protocol {name}` was found.")
    for name in extra:
        errors.append(
            f"{name}: a new service protocol. Add it to SERVICES (and TOTAL_SERVICES), and give it the "
            "conformance note — see ADR-0030."
        )

    for name, (library, doc) in sorted(found.items()):
        note = NOTE.search(doc)
        if name not in SERVICES:
            if note:
                errors.append(
                    f"{name}: carries the service conformance note, but it is not a service protocol. "
                    "The carve-out is scoped by name (ADR-0030) — remove the note."
                )
            continue

        expected = SERVICES[name]
        if not note:
            errors.append(
                f"{name}: missing the conformance note "
                f"(\"Conforming to this protocol outside `{expected}` ...\")."
            )
            continue
        if note.group(1) != expected:
            errors.append(f"{name}: the note names `{note.group(1)}`, expected `{expected}`.")

        reference = MOCK_REFERENCE.search(doc)
        mock = f"Mock{name}"
        if not reference or reference.groups() != (mock, expected):
            errors.append(f"{name}: the note must say \"use `{mock}` from `{expected}`\".")
        elif (mock, name) not in declared_mocks.get(expected, set()):
            errors.append(f"{name}: the note points at `{mock}`, which `{expected}` does not declare as a conformer.")

    return errors


SELF_TEST_SOURCE = '''
/// Covered.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockGoodService` from `TMDbTesting`.
///
@available(macOS 13.0, *)
public protocol GoodService: Sendable {}

/// Forgot the note.
public protocol BareService: Sendable {}

/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. To substitute this service in tests, use `MockLeakyClient` from `TMDbTesting`.
public protocol LeakyClient: Sendable {}

/// An extension point, correctly unannotated.
public protocol PlainClient: Sendable {}
'''

SELF_TEST_MOCKS = '''
public final class MockGoodService: GoodService, @unchecked Sendable {}
'''


def self_test() -> None:
    global SERVICES
    saved = SERVICES
    SERVICES = {"GoodService": TMDB_TESTING, "BareService": TMDB_TESTING, "GoneService": TMDB_TESTING}
    try:
        found = {name: (TMDB_TESTING, doc) for name, doc in protocols(SELF_TEST_SOURCE)}
        expected_names = {"GoodService", "BareService", "LeakyClient", "PlainClient"}
        assert set(found) == expected_names, f"extractor found {sorted(found)}"
        assert "@available" not in found["GoodService"][1], "attributes leaked into the doc comment"

        errors = check(found, {TMDB_TESTING: mocks(SELF_TEST_MOCKS)})
        flagged = {error.split(":", 1)[0] for error in errors}
        assert flagged == {"BareService", "LeakyClient", "GoneService"}, f"self-test flagged {sorted(flagged)}"
    finally:
        SERVICES = saved


def main() -> None:
    self_test()

    if len(SERVICES) != TOTAL_SERVICES:
        print(
            f"check-service-conformance: SERVICES lists {len(SERVICES)}, TOTAL_SERVICES says {TOTAL_SERVICES}.",
            file=sys.stderr,
        )
        sys.exit(1)

    found: dict[str, tuple[str, str]] = {}
    declared_mocks: dict[str, set[tuple[str, str]]] = {}
    for sources, testing in LIBRARIES:
        if not sources.is_dir():
            print(f"check-service-conformance: {sources} does not exist.", file=sys.stderr)
            sys.exit(1)
        for path in sorted(sources.rglob("*.swift")):
            for name, doc in protocols(path.read_text(encoding="utf-8")):
                found[name] = (testing, doc)
        mock_root = ROOT / "Sources" / testing
        declared_mocks[testing] = set()
        for path in sorted(mock_root.rglob("*.swift")):
            # Mock declarations can wrap their conformance list onto the next
            # line, so normalise `X:\n    Y` before matching.
            text = re.sub(r":\s*\n\s*", ": ", path.read_text(encoding="utf-8"))
            declared_mocks[testing] |= mocks(text)

    errors = check(found, declared_mocks)
    if errors:
        print("check-service-conformance: service-protocol conformance notes are out of step:", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        sys.exit(1)

    others = len(found) - len(SERVICES)
    print(
        f"check-service-conformance: {len(SERVICES)} service protocols carry the conformance note; "
        f"{others} other public protocols correctly do not."
    )


if __name__ == "__main__":
    main()
