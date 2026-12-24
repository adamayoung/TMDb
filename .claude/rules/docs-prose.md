---
paths:
  - "Sources/**/*.docc/**/*.md"
  - "README.md"
---

# Docs: what `make build-docs` does not check

**A Swift code fence is prose. Nothing compiles it.** `make lint-prose`
resolves each `<service>.<method>(<labels>)` call in `README.md` and the DocC
articles against the real API, and nothing checks the rest of a sample. When
you fix a stale call, grep the whole tree for its siblings: the same sample
usually lives in the README and in two articles.

**A missing curation line is silent.** DocC puts an uncurated symbol in a
default topic group and the build stays green. `make lint-curation` fails on a
public method missing from its service's page.

**An unqualified symbol link resolves only inside its own module.** From
another target's catalog, write the module-qualified form
(` ``TMDb/TMDbClient`` `) or a code span. A `package` symbol and a standard
library type always take a code span.

**A sync and async overload share one link path.** Adding the second breaks
the existing curation line; disambiguate with the return type.

**The narrative in `README.md` goes through no gate**: feature lists, service
tables and described behaviour are kept in step by hand. Its
`.package(from:)` version is checked (`make lint-readme-version`).

**After writing a new file here, read its last lines.** A `Write` has left
`</content>` or `</invoke>` at the end of a Markdown file, and neither the
docs build nor `markdownlint` reports it.

Conventions: the `document-swift` skill. Details: `knowledge/gotchas.md`.
