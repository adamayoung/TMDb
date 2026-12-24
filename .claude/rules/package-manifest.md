---
paths:
  - "Package.swift"
---

# `Package.swift`: three changes that pass locally and fail somewhere else

**A new target with a `.docc` catalog goes in the `exclude` block in the same
change.** Outside a docs build nothing claims the catalogs, and under
`-warnings-as-errors` the "unhandled files" warning fails every `make` build
and test target. A plain `swift build` stays green.

**A regular `.target` can never `@testable import`.** It compiles in debug,
with `--build-tests` and through the whole test suite, and fails only under
`swift build -c release`. Run `make build-release` after adding or changing a
non-test target.

**`swift-tools-version` is capped by the Linux CI container**
(`swift:6.1-jammy` in `.github/workflows/ci.yml`), not by Xcode. A bump past it
fails only in the `Build and Test (Linux)` job, after a fully green local run.

**A new test target's name is hardcoded in five places**, and missing one is
silent: [`testing.md`](../docs/testing.md#adding-a-test-target) lists them.

Details: `knowledge/gotchas.md`, under the entries with these titles.
