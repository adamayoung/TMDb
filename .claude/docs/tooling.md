# Build and Test Tooling

> Topic doc referenced from [`CLAUDE.md`](../../CLAUDE.md). Read before
> building or testing, choosing between `make`, the runner and Xcode, or
> running builds across worktrees.

## Full Builds and Suites Go Through the Runner

A full build or test run prints far more than anyone needs to read. Spawn the
`tooling-runner` agent (`.claude/agents/tooling-runner.md`, pinned to Haiku)
with **one** target and the **absolute package directory**:

> Run the `test` target: the TMDb unit test suite.
> Package directory: `/absolute/path/to/this/checkout`

Its targets are `build`, `build-for-testing`, `test` and `integration-test`.
It runs the `make` command, writes the full output to a `.build/last-*.log`
file, and returns a summary: status, counts, and failures as `file:line`.

- **Always pass the directory** (`git rev-parse --show-toplevel`). The
  subagent does not reliably inherit yours, and from a git worktree a bare
  `make` builds the main checkout: a green build of code without your change,
  or "no matching test cases found" for suites that exist.
- **Its report is a contract**: a `Directory:` line and a `Status:` line,
  always. Check the directory names your tree. `Status: refused` means the
  call was wrong (a missing or bad directory): fix the call, never fall back.
  A report missing those lines means the subagent died, so the run is void,
  not failed: run it again once, then fall back to `make -C <dir> <target>`
  and say that you did.
- **A count is not evidence that your new test ran.** A full-suite log names
  failures only, so `passed: 3105` reads the same whether a test you just
  wrote ran or never compiled into the bundle. When it matters that one test
  executed (a reproducer, the only live proof of a fix), run it alone with
  `swift test --filter "Suite/test"` and read its name in the output.
- **On a failure, read the log it names** before running anything again.

Run directly, without the runner: a single test, `make lint`, `make format`,
`make build-release`, and `make ci` before a PR.

## Common Commands

The full command set lives in the `Makefile`. The mandatory pre-PR gate is
`make ci` (lint, lint-markdown, test, integration-test, build-release,
build-docs).

`make lint` runs seven Python gates under `Scripts/` and then `swiftlint
--strict .` and `swiftformat --lint .`. Each Python gate checks something no
single-file linter can see (a protocol convenience that would witness its own
requirement, fixture hygiene, DocC curation, code samples that call a method
that does not exist, the README's package version, service conformance, and
the workflow gates' own tests). A failure in one is not a formatting problem,
and `make format` will not fix it: fix the defect the script names.

There is no `make test-ios` target. Run simulator tests
(iOS/watchOS/tvOS/visionOS) from Xcode using the **TMDb** (unit) or
**Integration** test plans.

**The `.xctestplan` files are gitignored (`.gitignore:9`) and untracked**, so a
fresh clone has neither and this Xcode route is unavailable until you create
them locally. Nothing in CI depends on them — CI and `make` both drive SwiftPM
directly — so a contributor without them loses only the simulator route, not
coverage. Don't plan work that edits them: they are not in the repo (a plan once
scheduled a sweep over files that don't exist, #398). **Worktrees do get them**,
via `.worktreeinclude`. `Integration.xctestplan` stores the TMDb credentials as
literal values, since Xcode can't read `settings.local.json` — treat it as
credential-bearing.

## Navigating Swift: Prefer the LSP over `grep`

For **symbol-level** questions, ask SourceKit-LSP rather than searching text.
`LSP` is a *deferred* tool, so load it once per session with
`ToolSearch("select:LSP")` — until then `Grep` is the reflex and the LSP simply
goes unused.

- `findReferences` / `incomingCalls` — who actually calls this. Grep hits here
  are polluted by mocks, DocC comments and string literals.
- `goToImplementation` — what conforms to this protocol (the protocol-backed
  services make this the common question).
- `hover` — a symbol's real type behind `any`, a generic, or a typealias.
- `workspaceSymbol` fuzzy-matches **very** loosely (`MovieService` returned 1161
  symbols); treat it as candidate generation, not lookup.

Two practical notes: the first call can fail with *server is starting* — that is
a cold start, retry once; and positions are 1-based with the character landing
**on** the symbol, or you get a silent "no hover information".

**Keep `grep` for** exact strings, JSON fixtures, Markdown, and non-Swift files.
The distinction that matters: grep answers *"what text appears where"*, the LSP
answers *"what does the compiler think this is"* — and for "find every site that
does X", only the second is trustworthy. ADR-0008 prescribed a grep to find
every path interpolation; it found four of eight, and the three it missed
carried a bearer-like credential for two months (issue #421).

## Inside Xcode vs. Terminal

Outside Xcode (terminal Claude Code), the runner uses `make`
(`make build` / `make test` / `make integration-test`); the `mcp__xcode__*`
server that `.mcp.json` registers is what a terminal session gets, but the
`make` route is preferred there. Inside Xcode (the native Claude Agent
integration) use the `mcp__xcode-tools__*` tools — which exist **only** inside
that integration, not in a terminal session. The full tool list, test-plan
selection (**TMDb** unit / **Integration**), and the xcsift output-formatting
details (`-f toon` local vs `-f github-actions` CI, `--Werror`, `pipefail`) are in
[`knowledge/gotchas.md`](../../knowledge/gotchas.md) under **Tooling**.

## Build Isolation and Sequential Builds

The `make` targets build with SwiftPM (`swift build`/`swift test`), not
`xcodebuild`, so there is no `-derivedDataPath`; the equivalent is the
scratch directory. Every target accepts an overridable `SCRATCH_PATH`
(default `.build`):

- Run builds **sequentially** within a worktree — concurrent `swift build`s
  fight over the same `.build` and cause SwiftPM lock contention and hangs.
- When multiple agents build at once in **separate git worktrees**, give each
  its own scratch dir, e.g. `make test SCRATCH_PATH=.build/agent-a`. Any path
  under `.build` is already covered by the `/.build` `.gitignore` rule.

## Without macOS

`make ci` is written for the Mac: its build and test targets pipe through
`xcsift`, and the docs build includes the Apple-only `TMDbIntelligence`
catalog. On a Linux machine or in a cloud session, run what the platform
allows and let the pull request's CI gate the rest:

- **Build and unit tests**: `make build-linux`, `make test-linux` and
  `make build-linux-release`, which run in the `swift:6.1-jammy` container
  CI's Linux job uses.
- **Integration tests**: `swift test --filter TMDbIntegrationTests` in the
  same container, with the `TMDB_*` variables passed through.
- **Lint**: the pinned Linux builds of `swiftlint` and `swiftformat`
  ([`code-style.md`](code-style.md)). Use the dynamic `swiftlint`, inside a
  Swift container built on Ubuntu 24.04 (`swift:6.2-noble`): the binary needs
  a newer glibc than the `jammy` image has, and `swiftlint-static` has no
  SourceKit and silently skips rules that need it. The `Scripts/*.py` gates
  and `markdownlint` run anywhere.
- **Left to CI**: the macOS build and tests, the other Apple platforms, the
  release build on macOS, and the docs build.

Say in the PR body which checks ran locally and which were left to CI. A
check nobody ran is not a pass.

## Shell Environment

Run shell commands directly — do not prefix them with
`source ~/.zshrc`. Required environment variables (`TMDB_API_KEY`,
`TMDB_USERNAME`, `TMDB_PASSWORD`) plus the two v4 credentials
(`TMDB_API_READ_ONLY_TOKEN`, `TMDB_API_USER_TOKEN` — without them the v4 suites
skip) are injected via the `env` block in `.claude/settings.local.json`, and
Homebrew tools (`gh`, `swiftlint`, `swiftformat`, `xcsift`, `markdownlint`) are
already on `PATH`.

```bash
make integration-test
gh pr create ...
```
