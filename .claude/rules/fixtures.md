---
paths:
  - "Tests/TMDbTests/Resources/**/*.json"
---

# JSON fixtures: what a passing decode test does not prove

**A fixture comes from a real response**, fetched with the TMDb MCP server
(`mcp__tmdb__*`). One you invented tests your belief, not the API. Capture it
from the live page, then cut repeated rows: provenance matters, size does not.

**Keys are snake_case, as TMDb sends them.** The decoder uses
`.convertFromSnakeCase`, which leaves a key with no underscore unchanged, so a
hand-written `"originalName"` decodes exactly like `"original_name"` and the
test proves nothing about the wire format.

**A "blank value" fixture uses `""`, not `null`.** The empty-string guards
(`decodeNonEmptyDateIfPresent` and its siblings) behave identically to plain
`decodeIfPresent` on `null` and on an absent key. Only `""` tells them apart.

**Every decoder branch needs a fixture**: all the optional appended
properties, paired with a "without appended data" test. A fixture is redundant
only when no branch depends on it, not because the type is decoded elsewhere.

**A fixture cannot back a test that expects the decode to throw.**
`decode(_:fromResource:)` records an issue before it rethrows, so the test
fails even though `#expect(throws:)` was satisfied. Build that input inline.

`make lint-fixtures` checks strict JSON, snake_case keys, and orphans in both
directions. Details: `knowledge/gotchas.md`, under **Testing**.
