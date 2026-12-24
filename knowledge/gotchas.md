# Gotchas & Lookups

Implementation quirks, tooling traps, and things that needed a lookup to resolve.
Entries are **grouped by topic within each section** (not strictly
newest-first — related traps sit together so a reader finds the family, not
just the latest instance). Keep each entry short, and **date every entry
that records an observation** (an undated entry can never be aged out; a few
undated evergreen conventions exist and are convention-shaped on purpose); link
an ADR if a decision came out of it. Cite the **PR** that did the work, not the
issue — see `README.md`.

## False green — the recurring failure family

A signal only proves what it measures. The costliest recurring mistake in
this project is accepting a passing signal as evidence of a claim it does not
measure. Before letting any green close a loop — "implementation done",
"ready to merge", "the API supports this", "the guarantee holds" — ask:
**would this signal look any different if the thing I'm claiming were
broken?** If not, it is not evidence; find the check that discriminates.

Instances, each with its countermeasure:

- **Green build of the wrong tree** — edits landed in the main checkout while
  the pristine worktree built green with baseline test counts (#361); the
  tooling-runner built the main checkout instead of the worktree (#397, fixed
  in #399). *Check: `git status` shows your diff in the tree that built.*
- **Pipe summary vs process exit** — `swift build` can exit 1 while `xcsift`
  exits 0, and toon `errors[]` can list a benign diagnostic on a passing
  build. *Check: the `pipefail` exit status is the verdict (see Tooling).*
- **Debug-green vs release-broken** — a `@testable import` in a non-test
  target passed debug, `--build-tests`, 2868 unit and 291 integration tests;
  only `swift build -c release` failed (#398). *Check: run the release build
  before declaring done — now a `/deliver` Phase 3 checkpoint (#400).*
- **"No failures" while a required check was still running** — a stale
  "ready" call read absence-of-red as green (#361). *Check: every required
  check is `COMPLETED` + `SUCCESS` on the current tip.*
- **HTTP 200 on an ignored query parameter** — TMDb returns 200 for bogus
  discover parameters (see `tmdb-api-notes.md`). *Check: assert the response
  content changed, never just the status.*
- **A test asserting a guarantee it cannot observe** — the memoising-actor
  gate test passed while unable to see joining callers: green by coincidence,
  flaky by construction (#401). *Check: make the assertion fail once (break
  the code or the input) before trusting its green.*
- **A new check wired only into `make`** — a lint gate added to the `lint`
  target never ran in CI, because the `Lint` job invokes `swiftlint` and
  `swiftformat` as inline steps and no workflow calls `make` at all. Green CI
  meant "nobody checked" (2026-08-07). *Check: grep `.github/workflows/` for
  the tool you just wired — see Tooling.*
- **A checker that passes on an empty scan** — pointed at a typo'd path, a
  static analyser found zero sites, satisfied "no violations", and exited 0.
  Its green was byte-identical to a clean tree's (2026-08-07). *Check: compare
  against an expected **set**, not a threshold, so an empty result fails; and
  run the analyser against a deliberately wrong input before trusting it.*
- **A test runner that collected nothing** — `python3 -m unittest discover`
  exits 0 when it finds no tests, and counts a skipped test as a success, so a
  renamed file or one `@unittest.skip` empties a gate while it stays green
  (2026-08-20, PR #476). *Check: assert a collection floor **and** re-assert it
  against tests actually executed — see Tooling.*
- **N mechanical edits reported, wrong symbols edited** — a sweep script did a
  first-occurrence `str.replace` per file, so it stripped the default argument
  from `favouriteMovies` rather than `lists`, and still reported exactly the 36
  edits expected (2026-08-07). *Check: a matching edit **count** is not
  evidence; assert each edit landed on the symbol it was aimed at.*

The same discipline applies to this knowledge base: an entry that reads
confidently is not thereby true. `/review-knowledge` audits it against the tree.

When an instance's countermeasure becomes tooling-enforced, its bullet may be
retired; the family heading stays.

## Tooling

### `unittest discover` exits 0 when it collected nothing — and a skip counts as success

*2026-08-20 (PR #476).* Two separate ways a Python test gate reports green
without asserting anything. Both were verified directly, not inferred.

**Collected nothing.** `python3 -m unittest discover` ends in
`sys.exit(not self.result.wasSuccessful())`, and `wasSuccessful()` is True when
`testsRun == 0`. The `_NO_TESTS_EXITCODE = 5` that would catch it arrived in
**Python 3.12**; the `python3` on this repo's PATH is **Xcode's 3.9.6**, so a
renamed test file, a renamed directory, a wrong working directory, or a filename
that stops matching the default `test*.py` pattern silently empties the gate.
Running `discover` against an empty directory exits 0.

**Collected but skipped.** `wasSuccessful()` also treats a skip as a success, and
`testsRun` counts skipped tests — a two-test class decorated `@unittest.skip`
reports `collected: 2, testsRun: 2, skipped: 2, wasSuccessful: True`. So a
`@unittest.skipUnless` guard, or a `raise unittest.SkipTest` in `setUpModule`,
keeps a collection-count check green too.

`Scripts/run-script-tests.py` is the countermeasure: it asserts an **exact**
count before running (a loose floor lets a whole class vanish inside the slack)
and re-asserts it afterwards against `testsRun - skipped - expectedFailures`.

One unrelated 3.9 constraint in the same area: `discover`'s start directory must
be **importable**, so pass `top_level_dir` equal to the start directory (or add
an `__init__.py`) — otherwise it fails with *"Start directory is not
importable"*.

### A `Lint` step gated more widely than `Checkout` runs with no repository — and PRs ignore `on.paths`

*2026-08-20 (PR #476).* Two facts about `.github/workflows/ci.yml` that decide
whether a check you add actually runs.

**Every step in the `Lint` job — `Checkout` included — is conditioned on the
`changes` job's outputs**. So a step gated on a filter key that
`Checkout` is *not* gated on runs **with no repository checked out**. Widening a
step means widening `Checkout` with it: `Checkout`'s condition has to be the
union of every step condition in the job, which is why it reads
`swift || markdown || versioncheck` today while the swiftlint/swiftformat steps
stay on `swift` alone.

The macOS jobs add a second trap: their `runs-on` selects `xcode-27` vs
`ubuntu-latest` off `swift` alone, so a step there gated on a wider key that
*needs* Xcode would fail opaquely on `ubuntu-latest`. (`Lint` did the same until
2026-12-23; it now always runs on Linux.)

`Scripts/tests/test_workflow_gates.py` enforces both halves:
`test_checkout_condition_covers_every_step_condition` asserts the subset rule, and
`test_runner_selection_covers_every_step_condition` requires any step gated more
widely than the runner selection to carry a `# runner-safe:` comment saying why.

**`on.pull_request` carries no `paths:` filter.** So every PR triggers the
workflow regardless, and the `changes` job's `dorny/paths-filter` outputs are what
actually gate the work. Reason about the filter outputs when asking "will my check
run on this PR?"

### Merging to `main` does not run CI or Integration

*2026-12-23.* `ci.yml` and `integration.yml` have no `push` trigger. The ruleset
requires PR branches to be up to date and squash-merges them, so the merge commit
has the same tree the PR just tested, and re-running cost up to seven scarce macOS
jobs per merge. Consequences:

- **An all-green merge commit proves nothing about CI.** Its check runs come from
  CodeQL and Documentation only. Before a release, dispatch both workflows on
  `main` (`/cut-release` Phase 7).
- **Codecov's `main` baseline is weekly** (`ci.yml`'s Sunday schedule). A PR is
  compared with the nearest ancestor that has a report, which is why
  `.codecov.yml` sets `allow_coverage_offsets`. Dispatch `ci.yml` on `main` for a
  fresh one.
- **Only `main`'s caches are shared with new PRs**, and only the weekly run saves
  them. After a change to `ci.yml` or `Package.swift` (both in the cache key), each
  PR's first run is cold until the next Sunday run or a dispatch on `main`.
- If the up-to-date rule is ever relaxed, put the `push` triggers back.

### An issue template's field is a convention, not a schema — parse it defensively

*2026-08-20 (PR #474).* `.github/ISSUE_FILING.md` ends every issue body with
`**Breaking class:** none | source-breaking | behavioural | needs a decision`.
A read-only sweep of the board's `Ready` column found it written **three
different ways**, and a parser expecting the documented shape gets two of the
three wrong:

| Shape | Live example |
| --- | --- |
| Inline bold label, mid-paragraph, followed by prose rather than a bare value | issue 437 |
| Its own `## Breaking class` heading with the value in the sentence below | issue 448 |
| **Absent entirely** | issue 426 |

At the time, only 3 of the 12 issues in `Ready` carried the line at all. So any
automation gating on a template field needs (a) to accept more than one shape,
and (b) a **fail-closed default for absence** — the unlabelled issue is the one
nobody classified, which makes it the *last* thing to auto-approve, not a
convenient default. Same reasoning as *A fixture you invented tests your belief,
not the API*: read what is actually there, in quantity, before deciding what the
field means.

### GitHub Projects MCP: one `list_project_items` call gives status, fields and pagination

*2026-08-20 (PR #474).* `mcp__github__projects_list` /
`list_project_items` returns each item's `content.state` (`open`/`closed`)
alongside the requested `field_names`, plus `pageInfo.hasNextPage` and
`nextCursor`. So filtering a column to *open* issues with their `Priority` and
`Size` is **one paginated call**, not a per-issue follow-up — verified live.

Worth knowing because the two facts disagree in practice: a **closed** issue can
sit in a `Ready` column for as long as the board's automation takes to move it,
so `Status` alone is not a liveness test. Filter on both.

### A rule written in two files drifts, and the copy you didn't edit is the one that wins

*2026-08-20 (PR #474).* One delivery produced **three** instances, one of them a
security HIGH — so treat a rule stated in more than one place as a defect to fix
at the moment you notice it, not a tidiness issue.

- **The reflexive glob set.** `/deliver`'s Phase 0 listed three globs;
  `next-mode.md` §5b listed four. Phase 10's merge-drop keys on Phase 0's
  computation, so the missing glob — `.claude/workflows/**` — meant
  `/deliver auto merge next` could have squash-merged a rewrite of
  `deliver-panel.js`, the script defining the panel that authorises unattended
  work, with nobody reading the diff.
- **A board transition's owner.** A rule changed in `deliver/SKILL.md` was left
  stale in `.github/ISSUE_FILING.md` — a file whose own first lines say *"If this
  file and a skill ever disagree, this file is right."* A stale authoritative
  copy doesn't lag, it **overrides**: an agent reconciling the two concludes the
  new behaviour is unsanctioned.
- **An enumeration inside a single file.** A third test was added to a section,
  and two other lists in the *same file* still enumerated only the first two.

*Recurred 2026-08-20 (#482), four more times, in the delivery whose whole
purpose was closing this class.* The reflexive set turned out to have a **third**
copy (`deliver/references/worktree-lifecycle.md`) missing `.claude/workflows/**`,
while `SKILL.md` asserted the set was "quoted in exactly one other place". Then
three gate restatements outside `SKILL.md` were left keyed on the old wording —
**two of them by the commits that were fixing the other findings**. The pattern
worth internalising: across five review passes, **every** High finding was in a
*restatement* or in the *test*, never in the primary rule. The primary was right
from the first commit. Sweep the copies, and sweep again after each fix commit.

What makes this worse than ordinary duplication is that the *reader* picks the
copy, so which one wins is unpredictable. Countermeasures, cheapest first:

- **Name the set once and quote it by name** ("the reflexive set"), with each
  copy pointing at the other and saying *change both or neither*. Prose can't be
  compiled, so the cross-reference is the only thing making drift visible to
  someone reading one file alone.
- **Grep for the *old* wording after every edit** — including after a
  review-loop fix that changes the rule a second time. The first two commits of
  that delivery passed the sweep; the commit that *fixed* everything else
  reintroduced the drift, because the sweep had been run against the original
  change's wording rather than the fix's.
- **Prefer fail-closed defaults** where two lists gate the same thing, so a
  drifted copy under-permits rather than over-permits.
- **Mutation-test the executable check itself.** *(2026-08-20, issue 481.)* The
  countermeasure below is only as good as the test enforcing it, and in the very
  delivery that added one, the test was blind three separate ways — see *A test
  that asserts on prose can be blind* below. Adding the check is half the work;
  proving it fails is the other half.
- **Make the agreement executable when one copy is code.** If a format or value
  is *built* in code and *quoted* in prose, have a test read the prose file off
  disk and assert against it — then drift fails a gate instead of waiting for a
  reader to pick the wrong copy. Asserting against a string literal in the test
  does **not** count: that is a further copy, not a check on the others. See
  `Scripts/tests/test_build_run_list.py`'s `AntiDriftTests`, which parses every
  run-list example out of `next-mode.md` with the same regex the builder is
  paired with, and `Scripts/check-prose-call-forms.py` for the same idea applied
  to code samples. This caught a re-introduced grammar template in the very
  commit that removed the original (2026-08-20, PR #476).

### A test that asserts on prose can be blind — mutation-test it, don't read the green

*2026-08-20 (#482).* This repo now guards prose rules with tests that
read the skill files off disk (`Scripts/tests/test_deliver_selection_prose.py`,
`test_build_run_list.py`'s `AntiDriftTests`). Those tests are the countermeasure
for the entry above — and in one delivery **three** of them passed while checking
nothing. Each blindness mode is invisible from a green run:

- **A line window bleeds into its neighbours.** Asserting a token appears within
  6 lines before / 14 after an anchor: `SKILL.md`'s four gate predicates are
  consecutive bullets, so each one's window contained the next. Reverting a
  predicate left the test green because the *neighbouring* copy still supplied
  the token. Fix: split on blank lines **and** on list-item markers — a
  blank-line-only split does not separate adjacent bullets.
- **An edit to the test silently does not apply.** A string-replace whose
  needle had drifted updated the docstring but not the regex, so the file
  *described* behaviour it did not have. The docstring is not the test.
- **Narrative prose supplies the very token being checked.** A paragraph
  explaining a past drift names the glob it is describing, so unioning matches
  across "every paragraph mentioning X" masks a deletion from the canonical
  list. In one file the canonical list and its narrative were in the **same
  paragraph** — the sentence documenting the bug was hiding the bug.

**The only reliable check is to break the thing on purpose and confirm the suite
goes red.** A throwaway harness that reverts each guarded rule in turn costs
minutes and is the difference between a test and a decoration:

```text
revert 'selection missing or empty' -> RED     drop workflows glob (SKILL.md)   -> RED
revert 'planReview missing'         -> RED     drop workflows glob (next-mode)  -> RED
revert 'Release stranded'           -> RED     drop workflows glob (lifecycle)  -> RED
baseline                            -> GREEN
```

Two of those started GREEN. Prefer asserting a **canonical phrase** (here
"(`next` or `explicit`)") over bare substrings: a bare `next` is satisfied by any
`next-mode.md` link in view, and a bare `explicit` by the word "explicitly".

### Anti-drift tests must enumerate with `git ls-files`, never a filesystem glob

*2026-08-20 (#482).* `.claude/worktrees/` is gitignored
(`.gitignore:18`) but **present on disk**, and it holds a complete second copy of
every skill file — one per in-flight `/deliver` run, and concurrent runs are
explicitly sanctioned. So a test globbing `.claude/**/*.md` walks *other
branches'* checkouts: it is red locally and green in CI, non-deterministically,
depending on what someone else is delivering. Ask git instead
(`git ls-files -z '*.md'`), which restores the invariant that the tracked tree is
what is under test. Verified live: the worktree running that delivery was itself
one of the stale copies its own test would have read.

### A gate keyed on `git tag` passes vacuously in CI — the checkout has no tags

*2026-08-19 (#464).* `actions/checkout` fetches no tags by default, so any
check that compares against "the latest tag" sees an empty list in CI and
passes on the degenerate path — the **False green** family, one level down.
`Scripts/check-readme-version.py` therefore treats `CHANGELOG.md` as the
authoritative shipped-version record, not `git tag`. Two facts worth keeping
with it:

- **README's `.package(from:)` silently caps consumers.** SemVer reads
  `from: X.Y.Z` as `>= X.Y.Z, < (X+1).0.0`, so a stale major in the README
  snippet pins every copy-pasting consumer below the current release. #406
  caught exactly this by hand while preparing 19.0.0; the script now gates it.
- **The check has two arms by design** — README may match the newest *dated*
  release **or** the newest undated/unreleased section — so `/cut-release`'s
  pre-tag housekeeping PR (which bumps README before the tag exists) is not
  blocked by the very gate it feeds.

### Swift code fences in README and the DocC articles are prose — nothing compiles them

*2026-08-19 (#460).* A stale call form in a README or `*.docc` article code
sample is invisible to `make ci` and to `build-docs` (DocC renders fences, it
does not compile them), and fixing one occurrence leaves identical siblings
stale — #452 fixed a dead `search("…")` call in README while the same call
survived in two DocC articles; #459's README documented a
`tmdbClient.search.multi(query:)` that never existed. It took three
recurrences (PRs #359, #452 and #459) before #460 added
`Scripts/check-prose-call-forms.py`, which
resolves every `<service>.<method>(<labels>)` in those fences against
`TMDbClient`'s real service API. Two shapes to know: the one false positive is
a **local binding shadowing a service name**; and parsing whole fences rather
than line-by-line nearly doubled coverage (44 → 83 call forms).

### A new `.claude/agents/*.md` is spawnable immediately — but only in the session that wrote it

*2026-08-19 (#466).* Two observations that look contradictory and are both
true:

- **The authoring session sees it at once.** Writing
  `.claude/agents/check-diagnoser.md` made the harness announce the new
  `subagent_type` in the same session, before any restart — no lag.
- **Every other context lags.** A session already running when the file merges
  (and a worktree, whose skill/agent registry loads from the main checkout —
  see `knowledge/delivery-retros.md`) may not have the type until a fresh
  session. The failure is **silent**: the Agent tool starts a plain
  general-purpose agent for an unrecognised `subagent_type` rather than
  erroring, so the spawn "works" with none of the agent file's contract.

`/fix-pr-checks` §2 carries the operational fallback (announce, then re-spawn
as `general-purpose` with the agent file read into the prompt). The durable
fact is the asymmetry: don't fear the lag in the session that authored the
file, and don't trust type recognition anywhere else until a restart.

### `build-docs` cannot see a *missing* curation line — only a broken or ambiguous one

*2026-08-14 (#459).* `make build-docs` runs
`--warnings-as-errors`, which catches a `- ``method(a:b:)``` line pointing at
nothing and a line that resolves to two symbols. It does **not** catch an
omission: DocC folds an uncurated symbol into a default topic group silently, so
a forgotten line ships green and the only symptom is the method appearing under
"Instance Methods" instead of its topic.

`Scripts/check-docc-curation.py` closes it (from `make lint` and its own CI Lint
step). Two things keep it honest, and both were review findings rather than
foresight: an `EXPECTED_PAGES` census, because deleting an `Extensions/*.md`
page otherwise drops every method it covered out of the scan while the summary
stays cheerful; and counting declarations against curation lines rather than
comparing sets, because two overloads sharing a name and labels need **two**
lines and a set comparison is satisfied by either one.

### Two symbols with the same name and labels collide in DocC — disambiguate with the return type

*2026-08-14 (#459).* A DocC symbol link is name-plus-argument-labels
and nothing else, so a sync/async overload pair occupies one link path. Adding
`allTrending(inTimeWindow:language:) async throws -> TrendingPageableList`
alongside the existing synchronous
`allTrending(inTimeWindow:language:) -> PagedAsyncSequence<TrendingItem>` broke
the build on the *pre-existing* curation line:

```text
error: 'allTrending(inTimeWindow:language:)' is ambiguous at '/TMDb/TrendingService'
   ╰─suggestion: Insert '->TrendingPageableList' for 'func allTrending(…)'
```

Both lines then need a suffix — ``allTrending(inTimeWindow:language:)->TrendingPageableList``
and ``allTrending(inTimeWindow:language:)->PagedAsyncSequence<TrendingItem>``.
**Take the syntax from the diagnostic**, which spells out the exact string; the
repo had no disambiguated link before this, so there was nothing to copy.

The trap is that the *new* symbol is not what fails — the old curation line is,
in a file you may not otherwise be touching. Requirement/default-implementation
pairs do **not** collide (DocC folds them into one page), which is why 54 such
pairs coexisted for months; the collision starts the moment the second symbol
stops being the first one's witness.

### `make test` compiles with `-warnings-as-errors`; a bare `swift build --build-tests` does not

*2026-08-14 (#459).* The `Makefile` test targets pass
`-Xswiftc -warnings-as-errors`, so a warning — an unmutated `var`, an unused
result — fails them. Running `swift build --build-tests` by hand omits that
flag, compiles clean, and invites the conclusion that a `make test` failure is
fixed when it is not.

Reach for the direct build only to *read* an error `xcsift` has truncated, and
re-confirm the fix with the `make` target (or `/test`).

### An unreachable `catch` arm is a compile **error** under `--Werror` — ordering is enforced, not conventional

*2026-08-13 (#452).* When a `do`/`catch` chain needs a specific-case arm ahead of
a broad type arm — `catch TMDbError.cancelled` before
`catch let error as TMDbError`, because the latter matches **every** `TMDbError`
including `.cancelled` — that ordering looks like a convention a comment has to
defend. It isn't. Reverse the two and the compiler reports:

```text
error: case will never be executed
```

Verified empirically by reversing the arms and building (two reviewers had
disagreed about whether the compiler noticed). It surfaces as a *warning* in
SourceKit live diagnostics but as an **error** through
`swift build -Xswiftc -warnings-as-errors`, which is what `make build`,
`make build-tests` and `make build-release` all pass — so a mis-ordering cannot
reach CI, let alone merge.

- **Why it matters:** ordering here is load-bearing for correctness, not style. In
  `TMDbNaturalLanguageSearchService.search(matching:)` a reversal would report a
  *cancelled* search as `.searchFailed(.cancelled)` — re-breaking the
  cancellation semantics of [ADR-0018](decisions/0018-cancellation-as-tmdberror-case.md).
- **Still keep the behavioural test.** The compiler catches a reversal of two
  arms that overlap; it does not catch someone *deleting* the specific arm, which
  is a silent behaviour change. Belt and braces.

### The TMDb MCP's two network tools are swapped

*2026-08-14, verified live on network 49 (#457).* The names lie:

| Tool | Actually returns |
| --- | --- |
| `mcp__tmdb__details_copy` | `/network/{id}/alternative_names` → `{id, results}` |
| `mcp__tmdb__alternative_names_copy` | `/network/{id}/images` → `{id, logos}` |

Follow the names and you overwrite an alternative-names fixture with a logos
payload — a fixture that lies about the wire format, decoding to an empty
collection rather than failing. Both wrapper types are distinguishable by their
key (`results` vs `logos`), so assert on that key in any test built from these,
and a mis-capture fails loudly instead of passing empty.

### A new CI job gates nothing until the ruleset names it

*2026-08-21 (#490), corrected 2026-12-24.* This entry used to say that the branch
ruleset requires one check, the aggregate `CI` job. It doesn't: it lists checks by
job name, and `CI` is not one of them. The two `Test (<timezone>)` jobs weren't
either until PR #586 combined the platform and docs jobs and the list was edited to
match. The live list is the only one to trust:

```bash
gh api repos/adamayoung/TMDb/rules/branches/main \
  --jq '.[] | select(.type == "required_status_checks")
        | .parameters.required_status_checks[].context'
```

- **Adding a job:** it can go red while the PR merges green until its check name
  is in the ruleset. Also add it to the `ci` job's `needs:` list. That one list is
  enough, because the results are read with `needs.*.result`, and
  `Scripts/tests/test_workflow_gates.py` fails if a job is missing from it.
- **Renaming or removing a job:** the ruleset keeps waiting for the old name, so
  every PR is blocked until the ruleset is edited too.

`.claude/docs/testing.md` records the same hardcoded-in-N-places trap for
test-target names, which is now **five** sites, the fifth being the
`unit-test-timezones` matrix job.

Note also that the aggregate treats `skipped` as a pass, so the paths filter
decides what a green `ci` check actually proved. The `swift` key is deliberately
wider than `*.swift` — it includes `Tests/TMDbTests/Resources/**` (fixtures are
a build input of `TMDbTests`), `Package.swift`, `Scripts/**`, `Makefile`,
`Sources/TMDb/TMDb.docc/**`, `README.md` and `.github/workflows/ci.yml` — so a
fixture-only or ci.yml-only change *does* run the build/test jobs. The residual
gap is narrower: a PR touching only a **non-ci** workflow (`claude.yml`,
`codeql.yml`, `documentation.yml`, `integration*.yml`) sets only `markdown`, so
the build/test jobs skip and the aggregate passes on skips.

### A job no runner picks up has the result `abandoned`, not `cancelled`

*2026-12-23, seen in CI run 51030180030.* When GitHub can't find a runner for a job
("The job was not acquired by Runner"), the API and the web page show that job as
`cancelled` with no steps, but `needs.<job>.result` holds `abandoned`, a value
GitHub doesn't document. The aggregate `CI` job failed only on `failure` and
`cancelled`, so it went green with `Build and Test` never having run. It now passes
only on `success` and `skipped`.

- **Check `needs` results against the good values, never the bad ones.** The same
  goes for `if: needs.x.result != 'failure'`.
- **A red `CI` next to `cancelled` jobs with no steps is a runner shortage**, not
  the code. Re-run the failed jobs.

### CodeQL's traced `swift build` needs `--disable-sandbox` on macOS 27 — and it wasn't the Dependabot bump

*2026-10-22 (PR #513).* From 2026-09-24 every CodeQL run on `main` failed in
`swift build` before anything compiled, with `posix_spawn error: Bad CPU type in
executable (86)` naming `/usr/bin/sandbox-exec … tmdb-manifest`. SwiftPM runs
the compiled manifest under `sandbox-exec`, which is a SIP-protected binary, so
the CodeQL tracer can only hook it by relaunching a copy. On macOS 27 GA (runner
image `20260921.*`, build 26A428; the last green run was on beta 26A5406e) that
binary ships arm64e-only, and the copy is rejected.

- **The timing points at the wrong suspect.** The first red run was the push of
  a Dependabot `codeql-action` bump (4.37.8 → 4.38.1, CLI 2.27.0 → 2.27.1), but
  other projects pinned to older bundles hit the identical error. Reverting or
  pinning the action fixes nothing; diff the runner image version in the
  `Set up job` log before blaming the bump.
- **Fix:** `swift build --disable-sandbox` in `codeql.yml` only. It disables
  only SwiftPM's manifest/plugin sandbox; every Swift file is still compiled
  under the tracer, so coverage was unchanged (the database stayed at ~7.8 MiB
  of relations). It is safe here because no macros or build plugins run in a
  normal build (the DocC plugin loads only under `SWIFTCI_DOCC`). If either
  arrives, re-check it, and an `xcodebuild`-driven CodeQL build would need
  Xcode's own sandbox settings disabled too.
- **When to remove it:** only once a CodeQL release can trace arm64e system
  binaries; whether one has shipped was not checked. Test the removal with a
  `workflow_dispatch` run on the branch first.
- **A PR can't prove a `codeql.yml` change.** The workflow triggers only on push
  to `main`, the weekly schedule and `workflow_dispatch`, and the CI paths
  filter skips build/test for it (entry above). Run it on the branch via
  `workflow_dispatch` before merging, or the first real test is on `main`.

### No workflow runs `make` — a check added to a `make` target does not reach CI

*2026-08-07.* The `Makefile` and CI are **parallel implementations**, not one
delegating to the other. `.github/workflows/ci.yml`'s `Lint` job downloads
pinned binaries and runs `swiftlint --strict .` / `swiftformat --lint .` as two
inline steps; `build-test` runs `swift build` / `swift test` directly. Grep
confirms it: **`make` appears nowhere in `.github/workflows/`** except inside
comments.

So adding a step to the `lint` target (or to `ci`) gates only a local
`make ci` — an outside contributor, a GitHub-web edit, or a headless
`/fix-integration-failures` run (which verifies with the targeted suite, not
`make ci`) sails past it with a fully green CI. `Scripts/check-defaulted-witnesses.py`
shipped this way for one review round before it was caught.

**Wire a new check in both places**, and add its inputs to the `changes`
paths-filter — otherwise a PR touching only that script skips the whole job that
runs it.

Six checks are mirrored this way today — `check-defaulted-witnesses.py`,
`check-fixtures.py`, `check-docc-curation.py`, `check-prose-call-forms.py`,
`check-readme-version.py` (gated `swift || versioncheck`; the `versioncheck` key
is `README.md` + `CHANGELOG.md`) and `run-script-tests.py`, which runs **every**
suite under `Scripts/tests/` — the run-list builder's, the `/deliver`
selection-prose cases and the workflow cache-key cases — gated `swift || markdown`
because its inputs are `Scripts/**` (in `swift`) plus `.claude/**/*.md` and
`.github/workflows/**` (both in `markdown`). Each is a `make lint` prerequisite
*and* its own step in the CI `Lint` job.

**Prefer an existing paths-filter key over a new `outputs:` entry**, because a
filter key with no matching line under `outputs:` makes
`needs.changes.outputs.<key>` the empty string — the step never runs while the
job reports success, the same false green one level down. The curation check
reuses `swift` for that reason, and its input (`Sources/TMDb/TMDb.docc/**`) had
to be added to that key. Reuse is also why `.github/workflows/**` was folded into
the existing `markdown` key rather than given its own output.

The exception is when the *point* is to trigger **less**: `versioncheck` exists
precisely so a `CHANGELOG.md` typo stops firing the Apple build matrix and the
Linux build, which reusing a coarser key cannot achieve. Adding a key then means
threading it through four places — `outputs:`, the `No changes detected`
negative, `Checkout`'s condition and the step's own `if:`.
`test_every_filter_key_is_exported_as_an_output` and
`test_every_referenced_output_exists` now make the missing-`outputs:` half of
that executable rather than remembered.

### Removing a force-unwrap orphans its `swiftlint:disable` — `--strict` then fails

*2026-07-28 (#404).* Making a property optional let two
`URL(string: …)!` force-unwraps in `Company+Mocks.swift` become plain optionals.
Each was preceded by `// swiftlint:disable:next force_unwrapping`; with the `!`
gone those comments suppress nothing, and `make ci` runs `swiftlint --strict`,
under which **`superfluous_disable_command` is an error**. The build and the
whole test suite stay green — this fails only at the lint gate.

**When you delete a `!` or a `try!`, delete its `disable` comment in the same
edit**, and grep the file for orphans (`grep -n "disable:next" <file>`).

**The same trap fires on `file_length` when a file *shrinks*.** Moving
`ChangesService.swift`'s conveniences into a sibling file took it from 421 lines
to 192 (#459), leaving the `// swiftlint:disable file_length` at line 8
suppressing nothing — a `superfluous_disable_command` error. It is easy to miss
because the rule is normally reasoned about in the growth direction only: check
the line count of every file a split *empties*, not just the one it fills.

### Docs builds need their own scratch path — sharing one invalidates the other

*2026-07-27 (#401, fixed in #402).* `Package.swift` branches on `SWIFTCI_DOCC`:
the `=1` path **adds** the swift-docc-plugin dependency, the `else` path **sets
`exclude`** on the four `.docc`-bearing targets. Those are two different
dependency graphs *and* two different per-target source lists. Every `make`
target used to share one `SCRATCH_PATH`.

Verify the divergence in seconds — no build needed:

```bash
swift package resolve                 # no Package.resolved at all: zero dependencies
SWIFTCI_DOCC=1 swift package resolve  # two pins: swift-docc-plugin, swift-docc-symbolkit
```

Consequences:

- **Interleaving `make build-docs` with `make test` / `build-release` rebuilds
  far more than you expect**, because each flip changes the manifest under the
  shared build plan. `make ci` does this flip once by design.
- **It is actively destructive under concurrency.** If anything else is building
  into `.build` — notably fanned-out review subagents, which cannot see each
  other — a docs run re-resolves the manifest out from under an in-flight build.
  They then contend on `.build/.lock` and repeatedly redo invalidated work. The
  symptom is many `zsh` pipelines (each target is `swift … | xcsift`) pinned at
  100% for far longer than the work justifies. Observed: a 5-step gate reporting
  **69 minutes** against a true cost of a few.
- **Fixed in #402:** the three `SWIFTCI_DOCC` targets now use their own
  `DOCS_SCRATCH_PATH` (`.build/docs`), so a docs build never touches the
  directory the other targets use — after `make build-docs`, `.build/` contains
  only `docs`. **Keep it that way**: pointing docs back at `SCRATCH_PATH`, or
  adding a fourth docs target that forgets the variable, reintroduces all of the
  above.
- The same reasoning applies to any future manifest-conditional build mode: a
  build whose *manifest* differs needs its own scratch directory, not just its
  own flags.

Related and often mistaken for this: the live integration suite is *deliberately*
serialised — every integration suite carries `.integrationGate`, a global
semaphore, so the live tests run one at a time. That is long wall-clock by design, not contention —
don't "fix" it.

### A new target with a `.docc` catalog must be added to `Package.swift`'s exclude list

*2026-07-24 (#396; re-hit in #398).* The DocC plugin loads only under
`SWIFTCI_DOCC=1` (`make build-docs`). Outside a docs build nothing claims the
`.docc` catalogs, so `Package.swift`'s `else` branch `exclude`s each one —
**enumerated per target** (four today). Since Swift 6.4 / Xcode 27,
`-Xswiftc -warnings-as-errors` promotes the resulting "unhandled files"
package-load warning to an error, so a target whose catalog is missing from
that list fails **every** `make` build/test/release target — in CI (which pins
`Xcode_27.0`) and locally on any Xcode 27 toolchain — with:

```text
error: 'TMDb': found 1 file(s) which are unhandled; explicitly declare them
as resources or exclude from the target
```

- **Adding a target with a DocC catalog ⇒ extend the `exclude` block in the
  same change.** #398 added two catalogs, rebased cleanly onto #396, and
  compiled green under plain `swift build` — only `make ci` caught the
  omission, because the error needs `-warnings-as-errors`.
- `make build-docs` is unaffected either way — it sets `SWIFTCI_DOCC=1`, so
  the plugin handles the catalogs.

### A non-test target can never `@testable import` — it breaks `swift build -c release` only

*2026-07-24 (#398).* Sharing test fixtures between two test targets needs a
**regular** `.target` (SwiftPM does not let a `.testTarget` depend on another
`.testTarget`). But a regular target is in the **default build graph**, and
`@testable import TMDb` requires `TMDb` to be compiled with `-enable-testing`,
which only happens in **debug**. So `Tests/TMDbTestFixtures` compiled fine for
`swift build`, `swift build --build-tests`, and the whole test suite, and failed
only under `swift build -c release`:

```text
error: module 'TMDb' was not compiled for testing
```

That is `make build-release` — i.e. `make ci` and both CI *Build for Release*
jobs. **Debug-green proves nothing here; run the release build.**

- **Whole-module-optimization hides the culprit.** Release builds use WMO, so
  *one* offending file fails the *whole module* and the error is reported
  against whichever file the compiler reached first — in our case a file that
  had already been converted to a plain `import`. Don't trust the reported
  filename; grep the target for `@testable`.
- **Fix:** make the shared target build on public + `package` API only. Promote
  the few internals it genuinely needs (here `APIClient`, `APIRequest`,
  `APIRequestMethod`, and `DateFormatter.theMovieDatabase`) to `package`, which
  is package-wide but **not** visible to consumers, so the public API is
  unchanged. Converting all 27 `@testable` imports surfaced that exactly *one*
  internal symbol was actually needed.
- **`package` on a protocol's requirements is an error** — "protocol
  requirements implicitly have the same access as the protocol itself". Put
  `package` on the `protocol` declaration only.
- **What must stay behind:** a fixture for an *internal* type can't live in the
  shared target at all (an extension can't be more visible than its type), so it
  belongs in whichever test target `@testable`-imports it. Promoting such a type
  cascades into member-level access (memberwise inits, nested types) — usually
  not worth it.

### `hashFiles` over a pattern matching nothing returns the empty string

*2026-08-13 (#449).* GitHub Actions' `hashFiles(...)` does not error
when its glob matches no file — it returns `''`. A cache key built from one then
collapses to a **constant**:

```yaml
key: ${{ runner.os }}-swift-${{ hashFiles('**/Package.resolved') }}   # -> "macOS-swift-"
```

This package declares **no external dependencies**, so SwiftPM never writes a
`Package.resolved` and that key had been constant all along. Because it was also
byte-identical to its own `restore-keys` prefix, every run was an exact primary-key
hit — and `actions/cache` **skips the save on an exact hit**, so the cache was
written once and then never refreshed again. It keeps serving build products from
whatever toolchain was current the first time, which is a good way to spend an
afternoon on a "works locally, fails in CI" that is neither.

Hash something that actually exists and actually changes. Hashing the workflow
file is a useful trick, because it carries the `DEVELOPER_DIR` Xcode pin — so a
toolchain bump invalidates the cache by itself:

```yaml
key: ${{ runner.os }}-xcode-${{ matrix.name }}-${{ hashFiles('.github/workflows/ci.yml') }}-${{ hashFiles('Package.swift') }}
restore-keys: |
  ${{ runner.os }}-xcode-${{ matrix.name }}-${{ hashFiles('.github/workflows/ci.yml') }}-
```

**Put the toolchain-bearing hash in the restore *prefix*, not just the key.** A
bare prefix re-imports the pre-bump cache on the very miss the key exists to
cause, so the key's promise is quietly undone one line below it. The cost of
that strictness is a genuinely cold build whenever the hashed workflow file
changes — including a comment-only edit. That is the intended trade.

**This idiom does not make the cache refresh every run, and saying so is an
overclaim worth avoiding.** The key is still constant *between* changes to the
files it hashes, so the save recurs **once per (workflow-hash, manifest-hash,
ref) tuple**. What it buys is that a toolchain bump — which lands in the
workflow file as `DEVELOPER_DIR` — invalidates the cache by itself, instead of
the cache being frozen at its first write forever. Both halves are measurable
(`gh api /repos/adamayoung/TMDb/actions/caches`, see *Proving what an Actions
cache actually did* below): on 2026-08-21 the pre-fix `macOS-swift-` entry on
`refs/heads/main` was created **2026-04-26** and had never been re-saved in 117
days, while the fixed idiom at `build-platforms` (cached until PR #586) held
three generations from four days of `ci.yml` edits. A `${{ github.run_id }}` component would make the
save per-run, at the price of a fresh multi-hundred-MB entry every run against
GitHub's 10 GB LRU-evicted per-repo cap — rejected in PR #493.

Same family as the `git ls-tree` entry below — a hashing primitive that degrades
to a constant instead of failing. **Sanity-check any computed key against its
degenerate value before trusting it.** `Scripts/tests/test_workflow_gates.py`
does exactly that as a committed check: it re-evaluates every cache key with
`hashFiles(g) -> ''` for any glob matching no tracked file, and requires a hash
to survive. It also requires each key to hash **its own** workflow file, since a
copy-pasted key that hashes a *different* workflow looks well-formed, passes
every other assertion, and silently reinstates the staleness.

### A hand-rolled config scanner agrees with itself — cross-check it against raw text

*2026-08-21 (PR #493).* A checker that parses config and then asserts on what it
parsed has a failure mode a floor does not catch: if the parser silently misses
an item, the inventory assertion compares only what it *did* find, agrees with
itself, and goes green. This bit **twice in one delivery**, both times surviving
into review:

- step discovery keyed on `- name:`, so a step written `- uses: actions/cache@v6`
  was invisible — and `claude.yml` already writes four steps that way;
- the `uses:` pattern then required an unquoted value, so
  `uses: 'actions/cache@v6'` was invisible too.

Both were **silent greens**: with a deliberately broken cache step in the tree in
either form, the suite reported zero failures.

The fix that works is a cross-check against **raw text the parser cannot
rewrite** — count lines matching the literal (`uses: actions/cache@`) and assert
it equals the number of structured records. Anchor it and make it
quote-tolerant, or it fails in the other direction: these workflows discuss
`actions/cache` in comments, and a bare substring count turns that prose into a
false red naming a step that does not exist.

Two corollaries:

- **A floor over several sources must be per-source.** One
  `assertGreaterEqual(checked, 10)` across six workflows was satisfiable by
  `ci.yml`'s 16 literal paths alone, so the other five could each parse to zero
  and still pass. Per-file exact counts fail the moment one file stops parsing.
  Same argument `Scripts/run-script-tests.py` already makes for
  `EXPECTED_MINIMUM` — it generalises to any aggregate over multiple inputs.
- **Give the parser synthetic inputs, not just the real files.** Tested only
  against the six workflows in the tree, a scanner is only ever tested on the
  shapes this repo happens to write today, which is exactly how the quoted form
  survived a full review round. `StepScannerTests` pins the shapes that matter,
  including the ones that must *not* match.

### Proving what an Actions cache actually did

*2026-08-21 (PR #493).* Reasoning about `actions/cache` from the YAML alone is
how both a wrong fix and a wrong *refutation* of a fix got proposed in one
delivery. The repo's cache state is readable:

```bash
gh api /repos/adamayoung/TMDb/actions/caches --paginate \
  --jq '.actions_caches[] | [.key, .ref, .size_in_bytes, .created_at, .last_accessed_at] | @tsv'
gh api /repos/adamayoung/TMDb/actions/cache/usage
```

Two traps in reading it:

- **Caches are ref-scoped**, so one key legitimately appears more than once —
  typically `refs/heads/main` plus `refs/pull/N/merge`. "Two entries with the
  same key" is **not** evidence that a re-save happened; a delivery built a
  post-merge proof on exactly that and it was invalid in both directions.
- **`created_at` vs `last_accessed_at` is the signal.** Created once and read for
  months = written once and never refreshed. A moving `created_at` for a given
  key = the save is recurring.

The unambiguous positive proof is the cache step's own post-job log:
`Cache saved with key: …` versus `Cache hit occurred on the primary key …, not
saving cache`. Read it with `gh run view <id> --log`.

Sizes matter for any change that increases save frequency: entries here are
65–151 MB and the repo total was 1.80 GB over 22 entries, against a **10 GB
per-repository cap with LRU eviction** shared across all workflows.

The wider lesson: when a review finding turns on how an external system behaves,
go and measure that system before accepting *or* rejecting the finding. Here a
reviewer's blocker cited a live cache entry as proof a fix could not work; the
same API showed that entry had rotated three times in four days, which settled
it.

### `git ls-tree` doesn't support `:!exclude` — and fails into an empty hash

*2026-07-29.* Building a content stamp over "everything except `knowledge/`",
the obvious form is a silent trap:

```bash
git ls-tree -r HEAD -- . ':!knowledge'   # fatal: pathspec magic not supported
```

`ls-tree` (unlike `git diff` / `git log` / `git ls-files`) has **no exclude
pathspec magic**. Piped into `git hash-object --stdin`, the failure feeds it
**empty stdin**, which hashes to git's empty blob
`e69de29bb2d1d6434b8b29ae775ad8c2e48c5391` — *every time*. So two "stamps"
compare **equal** and the check passes while measuring nothing. A textbook
member of the **False green** family at the top of this file: the signal looks
identical whether or not the thing being checked is broken.

Use a line filter on the output instead — `ls-tree -r` emits
`<mode> <type> <object>\t<path>`, so the tab keeps the path field unambiguous:

```bash
git ls-tree -r HEAD | grep -v $'\tknowledge/' | git hash-object --stdin
```

**Always sanity-check a hash against the empty blob** before trusting a
pipeline that computes one. Verified while designing the `/deliver` resume
stamp, which needs a hash that survives `/pr`'s rebase (so a commit sha is
unusable) and ignores the pipeline's own `knowledge/` bookkeeping commits.

### The build/test tooling-runner runs in the main checkout, not the active worktree

*2026-07-24.* During a `/deliver` in a worktree, the `tooling-runner` (Haiku)
subagent behind `/build` / `/build-for-testing` / `/test` / `/integration-test` —
and Agent-tool subagents generally — execute in the **main checkout**, not the
worktree the conductor switched into. So `make test` spawned that way builds
`main`'s pristine sources, **misses the worktree's committed changes**, and
(compounded by the toon `errors[]` quirk below) misreports. **Detect it:** the
run's `.build/last-*.log` lands under the **main checkout** and the worktree's
`.build/` has none — or, when the worktree adds a *new* suite, the run reports
**"no matching test cases found"** for a `--filter` naming suites that plainly
exist (observed 2026-07-24, #397).

**Fixed 2026-07-24** — the four skills now pass `Package directory: <absolute
CWD>` in the task, and `tooling-runner` refuses to run without it, verifies
`Package.swift` is there, uses `make -C "<dir>"` with absolute log paths, and
echoes the directory it used. So the failure mode is now an explicit error
rather than a plausible-looking wrong answer. **If you see a runner report
without a `Directory:` line, it predates the fix — treat its result as
untrusted** and re-run. **Prefer `make -C "<dir>" test`** as the fallback: it
runs in the worktree CWD *and* takes the filter from `Makefile`'s `TEST_TARGET`,
so it cannot drift.

Going direct via `Bash` means hand-writing the filter, and **all four**
unit-test targets must be named:

```bash
swift build --build-tests --scratch-path .build
swift test --skip-build --scratch-path .build \
  --filter "TMDbTests|TMDbTestingTests|TMDbIntelligenceTests|TMDbIntelligenceTestingTests"
```

A hand-copied two-target filter runs half the suite and reports green — at the
exact moment this entry says to distrust the runner, i.e. when a narrower green
is least likely to be questioned (**False green**, top of this file). Check it
against `Makefile:2` before trusting it.

**Extended 2026-07-29** — the `Directory:` / `Status:` lines are now a
**contract**, and refusals report in the same shape (`Status: refused —
<reason>`). That closes a hole: a refusal is a *caller bug* and carried no
`Status:` line, so a naive "missing lines ⇒ fall back to `make`" rule would
have converted this loud detector into a silent success path — the exact
failure it was built to prevent. Callers now branch on shape: `refused` →
hard error, never a fallback; `passed`/`failed` → a real result; **absent or
malformed** → the subagent died, the run is *void* (not failed), re-invoke once
then fall back with disclosure. The four skills carry the table.

### Worktrees: the lock outlives the session, and `.claude/worktrees/` isn't there

*2026-07-29.* Four facts that together broke `/deliver`'s GC sweep, all verified
first-hand while rewriting it:

1. **`.claude/worktrees/` is a CWD-relative path that does not exist *inside* a
   worktree.** Any sweep doing `ls .claude/worktrees/` from a worktree
   enumerates **nothing** and reports success — a garbage collector that is
   clean because it looked in the wrong place (**False green**, top of this
   file). Enumerate with **`git worktree list --porcelain`**.
2. **That listing reports the *main checkout* first**, and every worktree of the
   repo — including any you made by hand, anywhere on disk. Filter to
   `<main-root>/.claude/worktrees/` before acting, or a sweep will happily
   remove a workspace `/deliver` never created.
3. **`EnterWorktree` *locks* its worktree**, and the lock **outlives the session
   that made it**:

   ```text
   .git/worktrees/<name>/locked
   claude session <branch> (pid 85995 start Wed Jul 29 19:28:23 2026)
   ```

   `git worktree remove --force` **refuses on a locked worktree**, so the
   dead-session worktrees a sweep most wants to reclaim are exactly the ones it
   cannot — while happily reporting them reclaimed. **`git worktree unlock
   <path>` first**, and `test -d` afterwards before counting a reclaim.
   The lock's PID is also the only *fact* about liveness: test it (`kill -0`)
   rather than guessing from a file's age.
4. **`git rev-parse @{u}` errors** (rather than returning false) on a
   never-pushed branch, so an "is it pushed?" proof must treat that as
   *unproven*, not as *failed*.

Related: `ExitWorktree` only removes worktrees **it** created this session — one
entered via `EnterWorktree(path:)` must be removed with `git worktree remove`
by hand, or the call silently no-ops while you report a reclaim
([ADR-0015](decisions/0015-durable-deliver-run-state.md)).

### In a worktree session, Bash refuses commands it can't prove stay inside it

*2026-08-12 (#432).* A worktree-isolated session guards `Bash`, rejecting
anything it cannot statically verify targets the worktree:
*"this command is too complex to verify that it stays inside the worktree; break
it into plain, separate commands."* It fires on shape, not on actual destination,
so it also blocks commands that were never leaving. Seen refusing:

- `jq … > "$tmp" && mv "$tmp" "$file"` and `curl -o <path>` where the path was
  built from a variable — including writes to `.git/deliver/` (the durable
  `/deliver` run file), which lives in the **common** git dir and is therefore
  outside the worktree path by design.
- Multi-stage pipelines with `$(…)` substitution, `for`/`while` loops over
  `curl`, and `cd "$SOMEWHERE"` followed by a redirect.
- *2026-08-13:* **ANSI-C quoting** — `grep -v $'\tknowledge/' in.txt > out.txt`
  was refused although both paths are worktree-relative. Any `$'…'` word seems to
  defeat the static check. Rewrite the pattern without it (here,
  `awk '$4 !~ /^knowledge\//'` over `git ls-tree`'s tab-separated output).

**For the `/deliver` run file the sanctioned route is now
`Scripts/deliver-runfile.py`** (ADR-0015 addendum, 2026-08-22):
`python3 Scripts/deliver-runfile.py set /abs/literal/path <dotted.path> <value>`
is single-purpose with literal arguments — the shape the guard accepts — and it
verifies its own postcondition, so a swallowed write exits non-zero instead of
looking like success. For everything else, workarounds in order of preference:
keep each command **single-purpose with fully literal paths** (`sed -i ''
's/…/…/' /abs/literal/path` succeeded where the `jq`+`mv` equivalent was
refused); write scratch output **inside** the worktree under `.build/`
(gitignored); or delegate the work to a subagent, which is not subject to the
caller's guard. `Edit`/`Write` on a path outside the worktree are refused too,
with a pointer to the worktree copy — which is wrong for `.git/`-relative
state, so reach for the script (run file) or `sed` (anything else) there.

**Some refusals are silent — assume nothing landed until you check.** *2026-08-20
(PR #474).* A `python3 - <<'EOF'` heredoc rewriting the `/deliver` run file in
`.git/deliver/` produced **no output, no error and no write**. The refusal above
at least announces itself; this one is indistinguishable from success, which is
the **False green** family again — and the file it silently failed to write was
the durable half of the delivery's state. The fix that worked, and generalises:
**stage the new content inside the worktree, then move it with a single
two-literal-path `cp`**.

```bash
python3 - <<'EOF'                     # writes .build/deliver-tmp/run.json — inside
...
EOF
cp /abs/literal/worktree/.build/deliver-tmp/run.json /abs/literal/.git/deliver/<id>.json
```

Whatever route you take, **verify with a `grep` for a string you just wrote**.
A write to `.git/` that reports nothing has told you nothing. For the run file
that verification is built in now — `Scripts/deliver-runfile.py` re-reads the
file and exits `2` when the value is not on disk — so the staged-`cp` idiom
above survives only for *other* out-of-worktree writes.

### `deliver-panel`'s `artifacts` must be an **array**, not a string

*2026-08-21 (#486).* `.claude/workflows/deliver-panel.js:94` does
`(input.artifacts || []).join('\n')`. Pass a newline-joined string — the obvious
thing, since that is what the jurors end up reading — and `.join` is not a
function on it, so the workflow throws at `workflow.js:88` **before any juror
spawns**. The failure surfaces as a dead panel, and a dead panel is a `stop`, so
a type slip in one argument reads as an adversarial verdict against the work.

The panel's own docs (`SKILL.md`, `references/auto-and-async.md`) list
`artifacts` among the facts-only arguments without stating its type, which is
what makes the string look right. Pass `["path", "path"]`.

### The `Workflow` tool resolves a repo-relative `scriptPath`

*2026-07-29.* The three embedded-script skills describe `scriptPath` only as
"the file path the `Workflow` tool returns", which reads as tool-managed. It
also accepts a **repo-relative path** — `Workflow({ scriptPath:
'.claude/workflows/deliver-panel.js' })` resolves and executes. That is what
makes a committed, version-controlled workflow script viable rather than
re-authored prose.

Three testing notes. A script's **argument-validation `throw`s run before any
agent spawns**, so guard rails can be exercised for free (the run fails with
`agent_count: 0`). Such a script **cannot be run standalone** with `node` — it
uses harness globals (`agent`, `parallel`, `phase`, `log`, `args`) and a
top-level `return`; run it by extracting the body and supplying stubs.

And to **parse-check** one without running it — the only pre-merge verification
available for a reflexive delivery, since the skill registry loads from the main
checkout and the edited script is never what executes — wrap it first. A bare
`node --check script.mjs` reports `SyntaxError: Illegal return statement` on the
harness's legal top-level `return`, which reads exactly like a real defect:

```bash
awk '/^```javascript$/{f=1;next} /^```$/{f=0} f' <skill>/SKILL.md > .build/s.mjs
sed -i '' 's/^export const meta/const meta/' .build/s.mjs   # export is illegal once wrapped
printf '(async () => {\n' > .build/w.mjs
cat .build/s.mjs >> .build/w.mjs
printf '})()\n' >> .build/w.mjs
node --check .build/w.mjs
```

The async IIFE reproduces the harness's async context, making both top-level
`return` and top-level `await` legal. Keep each command separate — the worktree
Bash guard refuses the `{ …; } > file` one-liner (see the entry above).

### The `Workflow` tool's contract is the schema authority — the sibling scripts are not

*2026-08-13.* `/review-knowledge` became the first workflow here to need a
**per-phase** model, and used the documented field for it:
`phases: [{ title, detail, model: 'fable' }]` — the `Workflow` contract says
plainly *"Add `model` to a phase entry when that phase uses a specific model
override."* No other script in `.claude/` had ever set it, because none had ever
had a per-phase split (`fix-pr-checks` varies model *per agent within one
phase*, where a phase-level key cannot apply).

The review agent flagged it **High** as an invented key that would either be
ignored — leaving the file asserting a mechanism that does not exist — or throw
at load. That was the right call from where it sat: the `code-reviewer` agent
has no `Workflow` tool, and the tool's `meta` schema is documented **nowhere in
this tree**, so it reasoned from the only evidence it had (four siblings, none
using the field) and read absence-of-the-situation as avoidance-of-the-field.
The finding was withdrawn once the contract was quoted back to it.

So: when a review disputes a `Workflow` schema question, settle it by quoting
the tool contract, not by surveying `.claude/`. And expect to have to — a
reviewer cannot verify these fields, so **the first use of any `Workflow` field
in this repo will read as fabricated**.

### `EnterWorktree` no longer uses the requested name as the branch name

*2026-07-05.* `EnterWorktree(name: "chore/deliver-retro-before-pr")` created the
worktree directory as `.claude/worktrees/chore+deliver-retro-before-pr/` (the
`/` becomes `+`) but named the **branch** `worktree-chore+deliver-retro-before-pr`
— not the requested name, as earlier deliveries observed. Since the branch is
what the PR and the conventional-prefix rule care about, rename it right after
entering: `git branch -m chore/deliver-retro-before-pr` (safe — nothing is
pushed yet). Check `git branch --show-current` after every `EnterWorktree`
rather than assuming the tool honoured the name.

### GitHub MCP: `/x/<toolset>` paths are exclusive, and `mergeable_state` ≠ `mergeStateStatus`

*2026-06-25.* When wiring the skills to the GitHub MCP ([ADR-0009](decisions/0009-github-mcp-over-gh-cli.md)):

- The hosted endpoint's `/x/<toolset>` paths are **exclusive, not additive**.
  Registering `https://api.githubcopilot.com/mcp/x/actions` mounts *only* the
  `actions` toolset and **drops** the default PR/issue toolset — so
  `pull_request_read`, `create_pull_request`, etc. silently disappear while
  `actions_*` work. Use `…/mcp/x/all` to get the defaults **plus** `actions` under
  one `mcp__github__*` namespace. (`/mcp` alone = defaults only, no `actions`.)
- `pull_request_read` method `get` returns the **REST** `mergeable_state`
  (lowercase `clean`/`blocked`/`behind`/`unstable`/`dirty`/`unknown`/`draft`), **not**
  `gh`'s GraphQL `mergeStateStatus` (uppercase `CLEAN`/`BLOCKED`/…). Any logic ported
  from `gh pr view --json mergeStateStatus` (e.g. `/watch-pr` merge-readiness, the
  BLOCKED→CLEAN lag) must key off the REST field and lowercase values.
- The MCP reply tool (`add_reply_to_pull_request_comment`) needs a numeric REST
  comment id, which `get_review_comments` does not return as a field. **Solved
  2026-08-07 — replies are on the MCP now**: the id is the `#discussion_r<id>`
  anchor of each comment's `html_url`. `gh api graphql` is the fallback, not the
  route. See `/review-pr-threads` §1 and
  [ADR-0009](decisions/0009-github-mcp-over-gh-cli.md).

### The `markdownlint --fix` hook turns a line-leading `#416` into an H1

*2026-08-13 (#449).* This repo cites issues and PRs as `#NNN`
everywhere, and prose is wrapped near 80 columns — so sooner or later a
reference lands at the **start** of a line. The `PostToolUse` hook then runs
`markdownlint --fix`, reads `#416 ship.` as a malformed ATX heading, and
"corrects" it by inserting a space:

```markdown
which is precisely the gap that let issue
#416 ship.
```

becomes a literal `# 416 ship` — a top-level heading in the middle of a
document. The prose is silently destroyed, and the file then fails the gate on
`MD025/single-title/single-h1` (plus a knock-on `MD001`) pointing at a heading
you never wrote.

It fails loudly, which is the saving grace — but the error names a heading
problem, not the rewrite that caused it, so it reads as nonsense until you look
at the file.

**Keep an issue reference off the start of a line**: reflow the sentence, or
write it as "issue 416" in words. Worth a glance at `git diff` after editing a
`knowledge/` file — the hook edits after you write, so what you wrote is not
necessarily what landed.

### A `Write` of a Markdown/DocC file can leak `</content>`/`</invoke>` into the file tail

*2026-06-24.* When creating a `.md` file with the `Write` tool, trailing
tool-call closing tags (`</content>`, `</invoke>`) can end up appended to the
file content. Neither gate catches it: `make build-docs` renders the unknown
inline text as ordinary prose (no warning), and `markdownlint` doesn't flag it
(`MD013` line-length is off in `.markdownlintrc`, and the tags aren't a lint
violation). Code review caught it in the published article. After a `Write` of a
docs/markdown file, verify the tail — e.g. `tail -3 <file>` or
`grep -nE '</content>|</invoke>' <file>`.

### DocC symbol links don't resolve across modules — use code spans in a second target

*2026-06-23.* The `TMDbTesting` target depends on `TMDb`, and its doc comments
initially used DocC symbol links to `TMDb`/stdlib types (`` ``GenreService`` ``,
`` ``TMDbError`` ``, `` ``Result`` ``). `make build-docs` failed: those links
resolve against the *current* module's symbol graph, so a cross-module symbol
isn't found (`'GenreService' doesn't exist at '/TMDbTesting'`). Module-qualifying
them (`` ``TMDb/GenreService`` ``) also fails when DocC builds that target's graph
in isolation.

- **Fix:** reference cross-module and stdlib types with **inline code spans**
  (single backticks) — `` `GenreService` ``, `` `TMDbError` ``. Reserve DocC
  `` ``links`` `` for **same-module** symbols (a type's own members).
- **Why it bites CI:** `make build-docs` runs
  `generate-documentation --warnings-as-errors` **without `--target`**, i.e.
  across *all* targets, so a second target's doc-link errors fail the build.

> **Update (2026-07-24, #398):** this is **conditional on how the docs
> are built**. Once the build passes `--enable-experimental-combined-documentation`
> with every doc-bearing target listed (as `documentation.yml` and
> `make generate-docs` now do), the module-qualified form **does** resolve:
> `` ``TMDb/TMDbClient/languageModelTools`` `` builds clean under
> `--warnings-as-errors` and produces a real link. Prefer it over a code span
> when you want navigation — a code span silently loses the link. The
> **unqualified** form (`` ``TMDbClient`` `` from another module) still fails
> either way, and stdlib types still want code spans.

### `make ci` skips the Linux build — CI has a separate `build-test-linux` job

*2026-06-23.* `make ci` does **not** run `make build-linux` (it's lint,
lint-markdown, test, integration-test, build-release, build-docs). Linux
portability is instead gated by `.github/workflows/ci.yml`'s **`build-test-linux`**
job (container `swift:6.1-jammy`), which runs the full trio — `swift build
--build-tests`, `swift test` over all four unit-test targets, and
`swift build -c release`. So when Docker isn't available locally to run
`make build-linux`, the PR's CI is the authoritative off-Apple check — don't
treat a missing local Linux build as a blocker.

A second Linux job, **`unit-test-timezones`**, runs the same four unit-test
targets in the same container under a two-zone `TZ` matrix (see
[ADR-0029](decisions/0029-day-precision-dates-at-gmt.md)). It exists to prove
time-zone independence, not portability, but it does mean the unit suites now
execute on Linux three times per PR. `build-test-linux` remains the only job
that builds for **release** there.

**One carve-out, added 2026-08-12 (#433).** For a **hand-rolled concurrency
primitive** — a continuation wrapper, a lock, an `@unchecked Sendable` box —
run `make test-linux` *before* opening the PR if Docker is up. That class is
invisible to every Apple-side gate and to a diff-reading reviewer: an
uninitialised read in `ResumeOnce` was `nil` garbage on Darwin and passed 3144
tests, `make ci`, two review passes, a security review and an independent
grader, then segfaulted on Linux and wedged the runner so hard it ignored both
GitHub's concurrency cancel and `gh run cancel`. Everything else (`#if os(…)`,
ordinary portability) fails loudly at compile time and can safely wait for CI.
Docker down → say so and flag the PR Linux-unverified, don't skip silently.

### `swift-tools-version` is floored by the Linux CI container, not by Xcode

*2026-08-13 (#456).* Raising `Package.swift`'s `swift-tools-version` is
invisible to every Apple-side gate: `make ci` and all macOS jobs run on
`xcode-27` (Swift 6.4), which loads any manifest at or below 6.4. The binding
constraint is the **`build-test-linux`** job's container, pinned to one exact
toolchain in `.github/workflows/ci.yml` — `swift:6.1-jammy` today. SwiftPM
refuses a manifest whose tools-version exceeds the toolchain running it, so a
bump past the container's version fails **only** there, after a fully green
local run. Since the 6.1 bump the two are **exactly equal, with no headroom**:
the next `swift-tools-version` raise must bump the container image in the same
PR, in **both** places it is pinned — `.github/workflows/ci.yml`'s
`build-test-linux` job and the `Makefile`'s `SWIFT_CONTAINER_IMAGE` (which backs
`make build-linux` / `make test-linux`). They are parallel implementations, not
one delegating to the other; see *No workflow runs `make`* above.

### Edits can land in the main checkout instead of the active worktree

*2026-06-23 / updated 2026-06-24.* Two variants of the same trap when working in a
git worktree (e.g. `/deliver`):

- **Fanned-out subagents** — file-writing subagents sometimes wrote to the **main
  checkout** path (`…/TMDb/Sources/…`) instead of the active worktree, despite the
  worktree path being their working directory. Give them **absolute worktree
  paths** for every file.
- **The conductor's own edits** — files `Read` *before* `EnterWorktree` yield
  **main-checkout absolute paths**; continuing to `Edit` those exact paths after
  entering the worktree writes to `main`, not the worktree (they share `.git` but
  have **separate working dirs**). The build/test then runs against the *pristine*
  worktree and returns **baseline** counts (e.g. unchanged total), masking that the
  edits never landed. After `EnterWorktree`, re-`Read`/edit via worktree paths.

Either way: **verify `git status` shows your diff *in the worktree*** (and the main
checkout stayed clean) before trusting a green run. To rescue edits already made on
`main`: `git -C <main> stash` then `git -C <worktree> stash pop` (stash is shared
across worktrees).

### swiftlint `file_length` / `type_body_length` — split into a `+Feature` extension file

*2026-06-22.* Adding a new `block(for:)` formatter plus its helpers to
`ToolOutputFormatter.swift` (and the matching cases to `ToolOutputFormatterTests.swift`)
tipped both over swiftlint limits: **`file_length` is 400 lines**, and
**`type_body_length` is 250** (excluding comments/whitespace). The fix is the
pattern the codebase already uses for large types — move the new code into a
dedicated `Type+Feature.swift` extension file (e.g. `ToolOutputFormatter+Credits.swift`)
and put new tests in a **separate `@Suite struct`** file.

- **Gotcha when splitting an extension across files:** `private` members are
  visible only within the **same file's** extensions. A helper shared by the new
  file (here `sanitize(_:)`) must be promoted from `private static` to internal
  `static` — `fileprivate` won't reach across files either. `internal` carries no
  `///`-doc requirement (only `public` does), so promoting it is cheap.
- Worth checking the line count before piling onto any already-large
  formatter/aggregator file.
- **When splitting isn't practical** (e.g. a generated `Mock<Name>Service` whose
  length is inherent to a large protocol), disable the rule per-file as the big
  source files already do (`// swiftlint:disable file_length`). But the
  **`blanket_disable_command`** rule treats the two rules differently: a
  never-re-enabled `file_length` disable is allowed, while `type_body_length`
  **must** be paired with a matching `// swiftlint:enable type_body_length` (or
  scoped `:next`/`:this`) — a blanket `type_body_length` disable is itself a
  violation. Disable only the rule a file actually trips, to avoid
  `superfluous_disable_command`.

### SourceKit live diagnostics lag newly-created files — trust the build

*2026-06-18.* After `Write`ing a **new** `.swift` file and referencing its
top-level symbols from another file, the editor's `<new-diagnostics>` repeatedly
reported `Cannot find 'X' in scope` and a spurious `No 'async' operations occur
within 'await' expression` (it couldn't yet see a new `actor`'s cross-actor
members). Every time, `swift build` / `make build-tests` reported **0 errors /
0 warnings** — and those run with `--Werror`, so a real issue would fail them.

- These are **indexing-lag false positives** from SourceKit-LSP; they clear once
  the next build updates the index. There is no config fix — it's inherent.
- **Trust `make build` / `make build-tests` as authoritative.** Do **not**
  investigate a "cannot find in scope" or a spurious `await` warning on a file you
  just created; rebuild instead of chasing it.

### swiftlint / swiftformat versions are pinned — drift causes false violations

- CI and local are pinned to **swiftlint 0.63.2 / swiftformat 0.61.1**; CI
  downloads the Linux builds of these exact versions.
- On Linux, use the zip's `swiftlint`, **not `swiftlint-static`**. The static
  build has no SourceKit, so it skips `statement_position` with only a warning
  and exits 0 on code the macOS build rejects. The dynamic build needs a Swift
  toolchain and `libxml2.so.2`, which is why the `Lint` job pins `ubuntu-24.04`
  (`ubuntu-latest` is 26.04, without that library). Without SourceKit it crashes
  rather than skipping the rule.
- A `superfluous_disable_command` error on **unchanged** files is almost always
  a version-drift artifact (a rule's behaviour changed between versions), **not**
  a real violation. Check `swiftlint version` against the pin before editing
  code — don't "fix" a non-issue.
- Homebrew silently drifts `swiftformat` (seen: 0.62.1 vs the 0.61.1 pin), which
  then flags **`wrapIfStatementBodies`** on unchanged files *and*, worse, makes
  the PostToolUse format hook reshape edited files away from CI's output.
  Reinstall the pin to `~/.local/bin` (which precedes Homebrew on `PATH`, like
  the swiftlint pin) from the release CI pins:
  `curl -fsSL https://github.com/nicklockwood/SwiftFormat/releases/download/0.61.1/swiftformat.zip`,
  unzip, and `install` the binary to `~/.local/bin/swiftformat`.

### `.swift-version` is SwiftFormat's `--swiftversion`, not an inert marker

*2026-08-13 (#456).* The repo-root `.swift-version` file reads like a toolchain
marker for swiftenv/swiftly, and **nothing** in the `Makefile` or the workflows
consumes it — but **SwiftFormat picks it up automatically**, logging
`Reading swift-version file at …/.swift-version (version 6.1)` on every run and
using it as `--swiftversion`. That value gates version-conditional rules, so
editing this one-line file changes formatting behaviour across all 1361 files
even though no build target references it. Treat a change here as a formatting
change and run `make lint` (`swiftformat --lint .`) before assuming it is
cosmetic — the 6.0 → 6.1 bump happened to reformat 0 files, but that is a
property of the rule set, not a guarantee.

### `make` build/test targets pipe through xcsift — the exit status is the verdict, not the summary

- macOS targets pipe compiler/test output through `xcsift`; the Makefile sets
  `set -o pipefail`, so a non-zero exit from `swift build`/`swift test`
  propagates through the pipe. **That guarantee is the Makefile's, not the
  shell's** — an ad-hoc `swift test --filter … 2>&1 | tail -20` typed at a
  prompt has no `pipefail`, so it reports **`tail`'s** exit status and comes
  back **0 with failing tests**. Set `set -o pipefail` yourself on any
  hand-rolled pipeline, or read the output rather than the status. (Observed
  while probing a deliberately-red test: exit 0, one failed expectation in the
  text.)
- Within a `make` target, **trust the pipeline's exit status over any
  rendering of its output** — the two can disagree in both directions:
  `xcsift` itself exits 0 on input whose producer failed (check `pipestatus`
  when debugging the pipe itself), and its `-f toon` `errors[…]` array can
  carry a benign package-load diagnostic with `null,null` coordinates while
  the build exited 0 — a subagent keying off that array once reported a
  passing build as failed.
- Install with `brew install xcsift`. Local builds use `xcsift -f toon` (TOON
  format); CI uses `xcsift -f github-actions` (GitHub annotations).
- Build targets pass `--Werror` (warnings-as-errors) and `2>&1` (compiler
  diagnostics are emitted on stderr). **Linux/Docker targets do not use
  xcsift.**

### The `xcode-tools` MCP only exists inside Xcode

- The `mcp__xcode-tools__*` tools are the native Xcode–Claude Agent integration;
  they are **not available** in a terminal Claude Code session. Fall back to
  `make` there.
- Inside Xcode use the `mcp__xcode-tools__*` tools (`BuildProject`,
  `RunAllTests`/`RunSomeTests`, `XcodeRead`/`XcodeWrite`/`XcodeUpdate`,
  `XcodeGrep`/`XcodeGlob`/`XcodeLS`) — **do not** use `mcp__xcode__*`, a separate,
  redundant server. Select the **TMDb** test plan for unit tests, the
  **Integration** plan for integration tests.
- There is **no `GetBuildLog` tool** — for build-error detail inside Xcode use
  `mcp__xcode-tools__XcodeRefreshCodeIssuesInFile` on the flagged file(s).

### `canImport` is not an availability test — and FoundationModels is unavailable per *symbol*

*2026-08-13 (#449), from issue #416.* A framework can ship on a
platform with every one of its symbols marked unavailable. Xcode 27's tvOS SDK
ships `FoundationModels.framework`, so `#if canImport(FoundationModels)` flipped
from **false to true** on tvOS — admitting code whose every symbol is
`@available(tvOS, unavailable)`. 149 errors, on guards that had been correct for
a year.

The `@available` did not save it, and this is the sharp edge: a trailing `*` in
`@available(iOS 26, macOS 26, visionOS 26, watchOS 27, *)` makes **unlisted
platforms available**, not excluded. `canImport` + a `*`-terminated `@available`
is not a platform gate. Use `#if canImport(X) && !os(…)`, or
`@available(tvOS, unavailable)`.

**The availability is asymmetric, so the right exclusion differs per file**
(read from the shipped SDK interfaces, not the docs):

| Symbol | tvOS | watchOS |
| --- | --- | --- |
| `SystemLanguageModel` | unavailable | **unavailable** |
| `LanguageModelSession` | unavailable | 27.0+ |
| `Tool`, `Generable`, `GenerationSchema` | unavailable | 27.0+ |

So tvOS needs the whole framework excluded, while watchOS only breaks where
`SystemLanguageModel` is touched. That is why `LanguageModelTools/` is correctly
gated `!os(tvOS)` alone while `NaturalLanguageSearch/` needs
`!os(tvOS) && !os(watchOS)` — an asymmetry that reads like an oversight and is
not. On watchOS the only `LanguageModel` conformer is
`PrivateCloudComputeLanguageModel`, which is not on-device, so a watchOS
Foundation Models planner is a product decision rather than a fix.

**The SDK's own `.swiftinterface` is the authority**, and Apple's published docs
lagged it here — they listed `SystemLanguageModel` as watchOS 27+ while the
shipped SDK marks it watchOS-unavailable. Reading it is cheap and settles
questions no local build can reach:

```bash
grep -B6 "class SystemLanguageModel" \
  "$(xcrun --sdk watchsimulator --show-sdk-path)/System/Library/Frameworks/FoundationModels.framework/Modules/FoundationModels.swiftmodule/"*.swiftinterface
```

> An earlier entry here recorded a watchOS `Unable to resolve module dependency:
> 'CoreImage'` failure inside the watchOS SDK's own `FoundationModels
> .swiftinterface`, and concluded you should verify watchOS availability "by
> reasoning + Apple's documented availability" instead of building. That bug is
> **fixed** as of Xcode 27.0 build `27A5237l` (re-probed 2026-08-13: zero
> occurrences, the build type-checks and succeeds). It had been masking a real
> `@available` violation exactly as it warned it might — issue #416 *is* that
> violation, and the reason-instead-of-build advice is a fair description of how
> #416 shipped.

### `make ci` builds macOS only — the other Apple platforms are gated solely by CI

*2026-08-13 (#449).* Sibling to the Linux entry above. `make ci`
compiles for the **macOS host and nothing else**: `swift build` cannot target
another platform, so iOS, tvOS, watchOS and visionOS are covered *only* by
`.github/workflows/ci.yml`'s **`build-platforms`** job. A green `make ci`
says nothing about the other four — and that gap is precisely what let issue
416 ship.

To check locally, there is no `make` target; go direct, and **sequentially**
(one Swift process per worktree):

```bash
xcodebuild build -scheme TMDb-Package -destination 'generic/platform=tvOS Simulator'
```

Two things that matter in that command:

- **`-scheme TMDb-Package`, never `-scheme TMDb`.** The `TMDb` scheme builds only
  the core target, so it compiles cleanly straight through a break in
  `TMDbIntelligence` — which is what #416 was. The CI job that was deleted in
  `da96567b` used `-scheme TMDb` and would not have caught it.
- **`xcodebuild build` does not compile the test targets** (unlike
  `build-for-testing`). Verified from a build log: exactly four library targets
  compile — `TMDb`, `TMDbIntelligence`, `TMDbTesting`, `TMDbIntelligenceTesting` —
  and zero test targets. So the CI matrix watches shipped code only.

Prefer `generic/platform=…` over a pinned `name=iPhone 17,OS=26.2` destination:
it needs the SDK only — no simulator runtime, no boot — and does not rot when the
runner image changes its device names.

### `Date.ParseStrategy` is lenient; `Date.ISO8601FormatStyle` validates

*2026-08-21 (#490).* The two date parsers Foundation offers are **not**
interchangeable, and the difference is invisible until it corrupts data.

`Date.ParseStrategy(format:)` **rolls out-of-range components over** rather than
rejecting them, so a malformed day parses to a real, plausible-looking date:

| Input | `Date.ParseStrategy` | `Date.ISO8601FormatStyle` |
| --- | --- | --- |
| `"2025-13-45"` | 2026-02-14 | throws |
| `"0000-00-00"` | -0001-11-30 | throws |

That matters wherever a parse failure is *tolerated*. `MediaListItem` decodes its
day-precision date with `try?` (deliberate, per
[ADR-0019](decisions/0019-decode-tolerance-policy.md)), so swapping its
`.iso8601` strategy for the shared `ParseStrategy` would convert `nil` into a
wrong date — silently, with no error to surface and no existing test failing.
The substitution was attempted during #426, measured, and reverted; see
[ADR-0029](decisions/0029-day-precision-dates-at-gmt.md).

*2026-12-02 (#491):* the shared decode path now validates — it parses with the
lenient strategy, then compares the parsed GMT calendar day against the digits
written and throws on a mismatch (`theMovieDatabaseDayPrecisionDate(from:)`).
Never call `Date(_:strategy:)` with `theMovieDatabaseDateStrategy` directly. The
rejection is pinned by
`DayPrecisionDateTests.dayPrecisionDateWithOutOfRangeComponentsThrows`, the
`MediaListItem` side by `MediaListItemDateToleranceTests`.

*2026-12-03 (#430):* `MediaListItem` no longer tolerates a malformed date — a
non-empty string `.iso8601` rejects now throws `DecodingError.dataCorrupted`,
matching `decodeNonEmptyDateIfPresent(forKey:)` on every sibling model (ADR-0019
limb 3). It still keeps `.iso8601` rather than the shared strategy, for the
trailing-time acceptance below; the rollover hazard above no longer applies to
it, since nothing there is swallowed any more.

`ISO8601FormatStyle` also **accepts a trailing time component and discards it**
(`"2025-10-26T14:30:00Z"` → GMT midnight on the 26th), which is why the tolerant
path survives the full-timestamp form some endpoints send.

### An `@available(*, unavailable)` overload does not block an existential parameter

*2026-08-21 (#490).* `APIRequestQueryItems` is
`[Name: CustomStringConvertible]`, so `queryItems[ifPresent: .startDate] =
someDate` compiles and stringifies via `Date.description` — putting
`"2024-01-01 00:00:00 +0000"` on the wire. The obvious structural fix is an
unavailable overload that makes the mistake a compile error:

```swift
@available(*, unavailable, message: "Format with DateFormatter.theMovieDatabase")
subscript(ifPresent _: Key) -> Date? { get { nil } set {} }
```

**It does not work.** `Date` conforms to `CustomStringConvertible`, so overload
resolution picks the existential subscript and the unavailable one never
participates. The guard compiles, every gate stays green, and it prevents
nothing. Verified with a mutation probe — a file assigning a `Date` built without
error — and reverted rather than shipped.

Two general lessons:

- **An unavailable overload only fires when it is the *better* match.** Against a
  parameter whose type the "wrong" argument already satisfies, it is dead code.
- **Mutation-test a compile-time guard exactly like a test**: write the code that
  *should* fail to compile and confirm it does. A guard that merely compiles
  proves nothing — the *detector whose green looks the same when it didn't run*,
  applied at the type level.

The working alternative in this repo is a `Scripts/check-*.py` guard wired into
`make lint` **and** CI, in the style of `check-defaulted-witnesses.py`.

### Extraneous `CodingKeys` cases break synthesized `Encodable`

*2026-08-12 (#440).* Adding a `CodingKeys` case with **no matching stored
property** — the normal way to decode a second key spelling, e.g. `name` alongside
`title` — stops `Encodable` synthesising, because nothing can produce a value for
that key. The compiler error names the conformance, not the extra case, so it
reads like an unrelated problem.

Every model here that decodes two key spellings already hand-writes `encode(to:)`
for exactly this reason — `CollectionListItem`, and `V4List` (a `comments` key
with no `comments` property). If you extend a `CodingKeys`, budget for the encoder
too, and decide deliberately which spelling it emits.

The reverse is fine, and is how you *skip* a property: a stored property absent
from `CodingKeys` is simply not encoded.

### A `package` symbol cannot be referenced by a DocC link

*2026-08-12 (#440).* ` ``droppedItemCount`` ` in a doc comment fails
`make build-docs` with `error: 'droppedItemCount' doesn't exist at '/TMDb/…'`
when the symbol is `package` or `internal` — DocC resolves public API only, and
the build is warnings-as-errors. Describe it in prose or use a code span. Same
family as the cross-module link trap.

### Check how a page is *built* before reasoning about its decode tolerance

*2026-08-12 (#440).* Three `PageableListResult` specialisations are never decoded
at all — `<MediaListItem>`, `<V4ListItem>` and `<ChangedID>` are assembled in
Swift from an already-decoded model (`TMDbListService`, `TMDbV4ListService`,
`ChangesService+Pagination`). The page type's decode behaviour, tolerant or
strict, simply does not apply to them, and a drop count reaches the caller only if
the hand-off passes it along explicitly.

This produced a wrong premise that survived into a plan and a commit message:
"`lists.items(forList:)` silently drops TV rows". It threw, exactly like
`lists.details(forList:)`, because both decode the same `MediaList`. Grepping for
the *request* type (`DecodableAPIRequest<…>`) answers it in one step.

### Carry a decode marker inside a `DecodingError`, not as a bare custom error

*2026-08-12 (#440).* To let a container skip one specific decode failure and stay
loud for the rest, you need to mark that failure. Throwing a custom `Error` from
`init(from:)` works, but leaks: every model's `init(from:)` is **public**, so a
consumer decoding their own cached JSON gets a type they cannot name, and
`catch let error as DecodingError` silently stops matching.

Throw `DecodingError.dataCorrupted` with the marker as its `underlyingError`, and
match on that. The public contract is preserved by construction, and it removes
any question about whether a custom error survives a given platform's
`JSONDecoder` — a `DecodingError` is that decoder's own currency, which matters
because Linux uses swift-corelibs-foundation's separate implementation.

### An all-dropped page doesn't shorten the sequence — it ends it

*2026-08-21 (#486).* Decode tolerance and auto-pagination interact, and the
interaction is worse than either alone. `PagedAsyncSequence` stops when a page
comes back with an empty `results` array — reasonably, since that is what the
last page looks like. But a tolerant container drops unmodelled rows *before*
assembling `results`, so a page whose rows are **all** unmodelled decodes to
zero results and is indistinguishable from the end of the data.

`allTaggedImages(forPerson:)` did exactly this: person 17419's first page was 18
`tv` rows out of 20, and pages that were entirely `tv` terminated the sequence
and discarded every later page. The visible symptom is a short *sequence*, not a
short page, so it does not look like a decode problem at all.

When you add or reason about a tolerant array, ask whether it sits behind a
`PagedAsyncSequence`. If it does, "we skip a few rows" is not the worst case —
"we silently stop" is.

*Fixed 2026-12-02 (#505).* Both paged sequences now treat a page with empty
`results` but `droppedItemCount > 0` as *short*: the item sequence walks past
it, the page sequence yields it empty and walks on. They only do so while the
endpoint reported `totalPages` — with no total there is nothing to bound the
walk (and `/person/{id}/tagged_images` ignores `page`, #488, so it would
re-serve the same dropped rows forever), so an all-dropped page still ends an
unbounded walk. The tolerant-array question above still matters for the
*unbounded* case.

The same "empty means done" rule is deliberate in the opposite case: with the
internal `deduplicatingByID:` option (#488), a page whose rows were **all**
yielded before ends the sequence. Only turn it on for an endpoint known to
repeat pages — on a live list whose order shifts between requests, a page of
already-seen rows would end the walk early.

## Testing

### Capture a fixture *from* the live page — don't paste the page in whole

*2026-08-21 (#486).* "Use real API responses, not assumptions" is right about
*provenance* and says nothing about *size*. A verbatim 20-row tagged-images page
came to 25KB — twice the largest fixture in the repo and four times the largest
`*-pageable-list.json` — because 18 of its rows were the same series repeated.
The bulk bought no extra decoder coverage at all.

Trim to a **row-subset of the captured page**: keep one row per decode branch
you need to exercise, keep every field of the rows you keep, and change no
values. That stays measured — every byte still came off the wire — while landing
in line with its siblings (the trimmed version was 6KB). Deleting whole rows is
safe; editing fields inside a row is what turns a captured fixture into an
invented one.

### A captured fixture cannot back a *throwing* decode test

*2026-08-21 (#486).* Two rules collide. `decode(_:fromResource:)`
(`Tests/TMDbTests/TestUtils/JSONDecoder+DecodeFromFile.swift:24`) calls
`Issue.record` before it rethrows, so a test asserting the decode *throws* fails
anyway — the recorded issue is a failure even though `#expect(throws:)` was
satisfied. Sidestepping that by adding the fixture but not loading it through
the helper leaves it unreferenced, and `Scripts/check-fixtures.py` rejects an
orphan.

So there is no shape in which a `.json` file under `Resources/json/` can carry a
throwing case. Use **inline JSON in the test**, pasted from the real captured
record so it is still measured rather than invented, and decode it with
`from: Data(json.utf8)`. `MediaListTests` is the worked example. The practical
consequence when planning: a change needing both a skip case and a throw case
ships one fewer fixture than it looks like it should.

### `MockURLProtocol`'s statics are process-global — a test that reads them back is order-dependent

*2026-08-20 (#469).* `MockURLProtocol.lastRequest` (and `data`, `failError`,
`responseStatusCode`) are `static`, and Swift Testing runs suites **in
parallel**, so several suites drive the same four slots at once. A test that
sets `failError`, performs a request, then reads `lastRequest` back to assert
what was sent **passes on its own and fails in the full run** — another suite's
request overwrote the slot in between. Observed as exactly that: green under
`--filter`, one failure at 3392 tests.

The lock inside the mock does not help; it makes each access atomic, not the
set-perform-read sequence. `.serialized` on your own suite does not help
either — it orders tests *within* the suite, not against other suites.

**Fix:** when a test needs to read back what the client sent, give it a
`private final class …URLProtocol: URLProtocol` in its own file with its own
storage, rather than sharing the common mock. Better still, have that protocol
**derive its response from the request in front of it** — the redaction test
builds its failure `NSError` from the incoming request's own URL, so the
assertion is about the URL the client really sent and there is no cross-test
slot to race on at all.

### A mock that traps on queue exhaustion turns a regression into a process abort

*2026-08-14 (#461).* `SequencingHTTPMockClient` calls `preconditionFailure` when a
request arrives with no result left enqueued. That is a *process*-level trap, so
under Swift Testing's parallel execution it takes unrelated suites down with it
and attributes the failure to nothing in particular.

It fires on exactly the regression such a test exists to catch. If a cache guard
wrongly drops a write, the follow-up read goes to the network instead of hitting
the cache — consuming one slot more than the passing run does.

So **enqueue one response more than a passing run consumes**, with a body that
names itself (`"should-not-be-refetched"`). The regression then fails as an
`#expect` mismatch naming the wrong body — legible and correctly attributed —
rather than aborting the run. Keep asserting the exact `performCount`, so the
spare slot cannot hide a genuine extra fetch.

### A camelCase key in a fixture is invisible — `.convertFromSnakeCase` accepts both

*2026-08-14 (#457).* `JSONDecoder.theMovieDatabase` sets
`.convertFromSnakeCase`, which rewrites `original_name` → `originalName` and
leaves a key **with no underscore unchanged**. So a hand-written `"originalName"`
lands on the same lookup key as the `"original_name"` TMDb actually sends: the
test passes either way, and proves nothing about the wire format. Four fixtures
carried this (`media-pageable-list`, `media`, `cast-role`, `crew-job`) — a class,
not a one-off, because nothing could see it.

`Scripts/check-fixtures.py` now fails the lint on any fixture key matching
`^[a-z0-9]+[A-Z]`. Two design points worth keeping if it is ever rewritten:

- **A parse failure must not mask a key defect in the same file.** Check the
  parsed structure when parsing succeeds, and fall back to a raw-text key scan
  when it does not. `media-pageable-list.json` had both defects at once; a
  parse-then-walk checker reports 3 camelCase files where the truth is 4, and the
  fourth survives the PR that was fixing exactly this.
- **No allowlist.** An always-empty allowlist is untested code and a one-line
  bypass. Add one only when TMDb genuinely sends a camelCase key, and give it the
  staleness check `check-defaulted-witnesses.py` applies to its census table —
  every recorded entry must still be found in the tree, so an entry that was
  fixed or removed fails the run rather than sitting there unexercised.

### "Redundant fixture" is a decoder-branch question, not a type question

*2026-08-14 (#457).* Deciding a fixture is safe to delete because "that model is
decode-tested somewhere else" is the wrong rule, and it is wrong in the direction
that loses coverage silently. `CLAUDE.md`'s fixture-completeness rule is
**branch**-level.

Three of fourteen deletion candidates were caught by re-classifying that way:

- `tv-series-alternative-titles.json` was the **only** fixture using the
  `results` key — a distinct arm of `AlternativeTitleCollection.init(from:)`
  (`titles` / `results` / `[]`) carrying the whole TV alternative-titles
  endpoint. The retained fixture exercises the `titles` arm only.
- `find-tvdb-id-tvshow.json` was the only fixture with a populated `tv_results`;
  the retained `find-results.json` has all four non-movie arrays empty.
- `find-imdb-id-movie.json` is `/find`-shaped where the retained fixture is
  details-shaped.

Before deleting a fixture, check two things: does its decode target have a
hand-written `init(from:)` whose branch this fixture is the only user of, and is
every key-path it contains **present and populated** in something a test actually
reads? An empty array in the retained fixture covers nothing.

### A fixture the author invented tests the author's belief, not the API

*2026-08-12 (#440).* Two bugs in one delivery were hidden by hand-written
fixtures that could not fail:

- `tv-series-details-append-response.json` gave the appended `lists` section
  TV-series-shaped rows with `"media_type": "tv"`. The real endpoint returns list
  *summaries* with no `media_type` at all, so the property was typed wrong and had
  always decoded to an empty array. The test asserted only `!results.isEmpty`.
- `MediaListItemTests` had a "TV show" case whose JSON carried `title` and
  `release_date` — keys TMDb never sends for a series. It passed while
  `lists.details(forList:)` failed on every real mixed list.

Both shapes are the same: a fixture invented from the model, then asserted
loosely enough that the invention is never challenged. Source a fixture from a
real response, and assert its *contents*, not that a collection is non-empty —
an emptiness check passes for a page that decoded nothing.

Related: an orphan fixture is worse still. `media-list.json` had **no consumer at
all**; `git grep` for a fixture's name before trusting that it covers anything.

### An empty-string-guard fixture must come from a real record — `null` passes either way

*2026-08-12 (#432).* `decodeNonEmptyDateIfPresent` and plain
`decodeIfPresent(Date.self)` behave **identically** on JSON `null` and on an
absent key. Only `""` tells them apart. So a hand-written "blank date" fixture
that uses `null` instead of `""` passes with *and* without the guard — the
regression test is void while looking green, and the same applies to
`decodeNonEmptyURLIfPresent`.

- **Capture the fixture from a record that genuinely returns `""`**, and record
  the source ID. Confirm the red step fails as a **thrown** `DecodingError`, not
  as a failed `== nil` assertion — a nil-mismatch failure means the fixture is
  wrong, not the code.
- **A fixture where every key is present cannot catch the sibling mistake.**
  Replacing synthesized `Decodable` with a hand-written `init(from:)` loses the
  compiler's guarantee that optionals use `decodeIfPresent`:
  `try container.decode(String.self, forKey: .character)` assigned to a `String?`
  compiles fine and then throws on every record that omits the key. Pair each
  model with a minimal-JSON test asserting **all** its optionals are `nil` — the
  "without appended data" pairing `CLAUDE.md` mandates is the only thing that
  catches this.
- Prefer a real record that is sparse in *two* ways at once. Here the blank-date
  fixtures are crew credits, which omit `character` entirely, so one fixture
  covers the empty-date branch and an absent-optional branch.

### A `#expect(throws: DecodingError.self)` test is a false green twice over

*2026-08-12 (#432).* Two independent traps when pinning "this input must throw":

1. **Copying `ImageSizeTests` uses a bare `JSONDecoder()`.**
   `ImageSizeTests.swift:49-55` decodes a single-value enum, so it needs no key
   strategy. Reuse that shape for a *keyed* model and there is no
   `.convertFromSnakeCase`, so an inline `{"media_type": …}` literal throws
   `keyNotFound(mediaType)` — never reaching the branch under test. Both are
   `DecodingError`, so the test passes for the wrong reason. Decode via
   `JSONDecoder.theMovieDatabase` and assert the **specific** case
   (`guard case .dataCorrupted(let context)`, then check
   `context.debugDescription`).
2. **`decode(_:fromResource:)` records the failure before rethrowing.**
   `Tests/TMDbTests/TestUtils/JSONDecoder+DecodeFromFile.swift:24` calls
   `Issue.record(error)` and *then* throws, so a fixture-based
   `#expect(throws:)` fails the test even when the throw is exactly what was
   wanted. Throws-tests must build their JSON inline via
   `Data(#"…"#.utf8)` and call `decode(_:from:)`.

### Guard consistently within a type, even for a value the API never sends

*2026-07-28 (#404).* Making `Company.logoPath` optional, the question was whether
the nested `Company.Parent.logoPath` needed the same empty-string guard. The
evidence said no: a 54-company sample found `logo_path` was `""` **zero** times,
and no sibling logo model (`ProductionCompany`, `WatchProvider`, `Network`)
guards it. So `Company` got `decodeNonEmptyURLIfPresent` (free — it already had
a custom decoder) and `Parent` was left synthesized.

That was the wrong cut. It produced an **asymmetry inside a single type**:
`Company.logoPath` mapped `""` → `nil` while `Company.Parent.logoPath` still
threw `DecodingError.dataCorrupted: Invalid URL string` on it — the very failure
the change existed to remove, surviving one level down. The independent rubric
grader caught it; three plan critics had split 2–1 on it beforehand.

- **"Matches the siblings" and "consistent within the type" can conflict.**
  When they do, prefer *within the type* — a reader of `Company.swift` sees both
  properties at once and cannot explain why they differ, whereas the
  cross-model difference is invisible in practice.
- **"The API never sends it" ranks the risk, it doesn't close the case.** It is
  a reason not to build elaborate machinery; it is not a reason to leave two
  neighbouring properties behaving differently for the same input.
- A nested type with synthesized `Decodable` needs its **own** `CodingKeys` +
  `init(from:)` to use the helper — roughly 15 lines. That was the real cost
  being weighed, and it was worth paying.

**Scope of the rule: same value class, not same file.** *2026-08-12 (#432),
where one of three plan critics read this entry as requiring
`decodeNonEmptyURLIfPresent` on `CreditMovie.posterPath` because the neighbouring
`releaseDate` had just been guarded.* That over-applies it. The #404 asymmetry was
two properties of **one value class** — `Company.logoPath` and
`Company.Parent.logoPath`, both logo paths, same wire shape, no explicable reason
to differ. A date behaving differently from a URL is not that: they are different
types with **measured** different API behaviour (see `tmdb-api-notes.md` →
*`/credit/{id}`*: dates are `""`, image paths only ever `null`), and every sibling
model leaves image paths unguarded. The test is *"could a reader explain the
difference in one sentence?"* — not *"are these two lines identical?"*. Guarding
here would have made `CreditMovie` the lone divergence across ~20 models and set
the precedent in all of them.

### Sweeping for a decode bug: sweep the *failure class*, not the property name

*2026-07-28 (#404).* Fixing `Company.logoPath`'s required decode, a
type-driven sweep for `let logoPath: URL` found two sites — the property and
the nested `Company.Parent`. It felt complete. It wasn't: `Company.originCountry`
is the *same bug* in a different property, and the very records that return
`logo_path: null` also return `origin_country: null` — so the fix would have
shipped with its own integration test still failing.

- **The sweep key was wrong.** "Every `logoPath: URL`" is a *name* sweep. The
  real class is **"every required decode on a model whose API returns sparse
  records"** — enumerate the model's `try container.decode(` lines and check
  each against real responses, rather than grepping the field you already know
  about.
- **Nested types hide instances.** `Company.Parent` has no `init(from:)` of its
  own, so its required decode is *synthesized* and invisible to a grep for
  `container.decode`. A file with one custom decoder can still have several
  decoding types — count the types, not the decoders.
- **Sample the population, don't spot-check.** One `curl` of an affected record
  showed `logo_path: null` and stopped the investigation there. Sampling 54
  companies took a minute and produced the whole field/nullability matrix (see
  `tmdb-api-notes.md`) — which is what proved `origin_country` was in scope and
  `description`/`headquarters` were not.
- **The sweep earns its keep by *excluding*, not only by finding.** *2026-08-12
  (#432).* Sweeping the whole `/credit/{id}` response tree did both: it turned up
  an unrelated live decode failure the issue never mentioned (`credit_type:
  "creator"`), **and** it cleared five URL decodes the plan had excluded on a
  single spot-check. The second half is what makes a narrow scope defensible in
  review instead of merely asserted — a measured "we checked, it isn't in the
  class" survives a reviewer; "the API probably never sends that" does not.

### When a shape is too rare to sample, bound it by where the model already decodes

*2026-08-24 (PR #504).* The entry above says sample the population rather than
spot-check. Sometimes the population will not yield, and then that advice has
nothing left to give — you need a different question, not a bigger sweep.

Modelling `collection` on `/person/{id}/tagged_images` needed to know whether
`CollectionListItem`'s four non-optional `String`s (`title`, `original_title`,
`original_language`, `overview`) are safe there. It matters because
[ADR-0019](decisions/0019-decode-tolerance-policy.md) limb 3 flips the failure
mode on modelling: an *unmodelled* type is skipped and counted, but a
**modelled** type whose payload is malformed fails the **whole page**. So the
sample has to clear the required fields, not merely find the row.

Tripling the sweep — 1,479 → 3,386 rows, 300 → 900 people — found **zero**
additional `collection` rows. Still exactly one, the same one. No amount of
further sampling was going to turn N=1 into evidence.

What settled it was asking **where else that model already decodes**:
`CollectionListItem` is the payload of `Media.collection` (`Media.swift`),
`Media` decodes from `/search/multi` (`MultiSearchRequest.swift`), and that
endpoint *does* return collection rows — 2 in 2,897 sampled, all four required
strings present and non-null. Those fields are therefore **already load-bearing
on a shipped path**, so modelling the tagged-images row adds no *new* failure
class. If TMDb ever nulls `overview` on a collection, `/search/multi` breaks
today, with or without the change.

The generalisable move: **"is this safe to model?" is usually the easier
question "is this model already exposed to this failure mode?"** — and the
answer lives in the type's existing decode sites, which are enumerable in
seconds, rather than in a population that may never produce a second sample.
Record the non-probative sample honestly (`tmdb-api-notes.md` says one row in
3,386, not "measured clean"), so the next reader does not mistake a lucky
singleton for clearance.

### `"podcast"` is the repo's stand-in for an unmodelled `media_type`

A test that needs a `media_type` the library does **not** model uses
`"podcast"` — an out-of-vocabulary value TMDb never sends, so it can never
become a real case and the test never needs re-pointing. It is used in six
files: `KeyedDecodingContainerMediaTypeTests`, `MediaListItemTests`,
`MediaListTests`, `PersonCombinedCreditsTests`, `V4ListTests` and
`TaggedImagePageableListTests`.

Reach for it rather than inventing one. Picking a *real* TMDb type that merely
looks inapplicable (`"person"` on a tagged image, say) reads as clever and is
worse: it needs a paragraph of justification, and it breaks the day someone
models that type — which is exactly what happened to the two tagged-image tests
that used `tv_season` as their example until `tv_season` was modelled (PR #504).

### An `async let` binding cannot be captured by `#expect(throws:)`

*2026-07-27 (#401).* Awaiting an `async let` inside the `#expect(throws:)`
closure fails to compile:

```text
error: capturing 'async let' variables is not supported
```

Use an explicit `Task {}` handle instead and await its `.value` inside the macro
— `let caller = Task { try await store.foo() }`, then
`await #expect(throws: TMDbError.unknown) { _ = try await caller.value }`. A
plain `let` task handle is capturable; the `async let` binding is not.

### `Date(iso8601:)` is not visible to `TMDbIntegrationTests`

*2026-06-24, path updated 2026-07-28.* The `Date(iso8601: "…")` convenience
initialiser lives in `Tests/TMDbTestFixtures/TestUtils/Date+ISO8601.swift` — the
**shared fixtures target**, which the unit-test targets get via
`@_exported import TMDbTestFixtures`. **`TMDbIntegrationTests` does not depend on
it** (`Package.swift`: its dependencies are `["TMDb", "TMDbIntelligence"]`), so
the helper is unavailable there. Using it in an integration test fails to compile
with a misleading *"argument passed to call that takes no arguments"* (Swift
resolves `Date(...)` to the argument-less `Date()`).

The integration target has no date-from-string helper; build dates there with
`Date(timeIntervalSince1970:)` (the existing convention, e.g. the
`video.publishedAt` assertions). This only surfaces when the **integration**
target compiles, so `/integration-test` catches it; a unit-only check may not.

> Originally filed as "exists only in the `TMDbTests` target". The helper moved
> to the shared fixtures target in the #398 extraction; the **conclusion**
> was unaffected, which is exactly why the stale path survived so long — the
> advice still worked, so nobody re-read the reasoning.

### Model-decode equality tests: build the expected value directly, not from an over-populated mock

*2026-06-19.* `Network` is `Equatable` over **all six** stored properties
(`id`, `name`, `logoPath`, `originCountry`, `headquarters`, `homepageURL`), and both
the `Network.mock()` helper and `Network.hbo` default `headquarters` **and**
`homepage` to **non-nil** values. When a decode test compares a decoded value
against an expected one built from a **minimal** JSON fixture entry (only
`id`/`name`/`logo_path`/`origin_country`), building the expected value with the
mock makes `#expect(decoded == expected)` **fail** on the two extra non-nil
fields.

- Construct the expected value **directly** — e.g.
  `Network(id:name:logoPath:originCountry:)`, leaving `headquarters`/`homepage`
  nil — so it matches exactly what the fixture decodes to. `TVSeasonTests` and
  `TVSeriesTests` both do this for their `networks` assertions.
- Generalises to **any** `Equatable` model whose `*+Mocks` helper over-populates
  optional fields: a mock is for convenience construction, not for asserting
  decode equality against a sparse fixture.

### Integration tests need live-API env vars, and can fail transiently

- `make integration-test` requires `TMDB_API_KEY` / `TMDB_USERNAME` /
  `TMDB_PASSWORD` (injected via `.claude/settings.local.json`). A missing var is
  a **precondition** failure, not a test failure.
- They hit the **live** API, so HTTP 429 / timeout / network are possible — a
  truncated log with no assertion failure is likely transient, not a code bug.
  Use `/diagnose-integration-failure` to attribute a failure.

## Public API

### Converting a payload-free public enum to a struct silently drops two implicit conformances

*2026-08-13 (#452).* Making a public vocabulary extensible by replacing
`public enum X { case a, b }` with a struct + `public static let` members (see
[ADR-0021](decisions/0021-extensible-public-vocabularies.md)) is *almost*
source-compatible: construction, `==`, `if case .a = x` and a `switch` with a
`default:` all keep compiling. Two things do **not** carry over, and neither
produces a diagnostic at the conversion site:

- **`Hashable`.** An enum with **no associated values** is implicitly `Hashable`
  even when it declares only `Equatable`, so `Set<X>` and `[X: T]` compile
  against it. A struct is not, so consumer code keying off the value breaks —
  with nothing at the declaration hinting the loss was deliberate.
- **`CustomStringConvertible`.** An enum interpolates as its bare case name; a
  struct interpolates as a **reflection dump**
  (`Intent(kind: TMDbIntelligence.SearchPlan.Intent.Kind.find)` instead of
  `find`). This one is worse than a compile break because it *compiles*:
  `NaturalLanguageSearchPlannerEvalTests` interpolates a `SearchPlan.Intent`
  into a **dictionary key** for its accuracy report, so the conversion would
  have silently destroyed that report's keys and its `%-12@` column alignment.

A **raw-valued** enum (`enum X: String`) loses a third: **`RawRepresentable`**.
A struct with a matching `rawValue` and `init(rawValue:)` looks the same and
does not conform, so generic consumer code stops compiling. Review caught this
when `HTTPRequest.Method` was converted (#428).

**Declare each explicitly on the struct, and treat them as compatibility
requirements rather than polish.** Pin each with a test — a `Set`/dictionary
round-trip, and a table asserting every member's `description` — because nothing
else will notice if they regress. Note this is a *conversion* hazard, not a
general one: a payload-**carrying** enum was never implicitly `Hashable`, so it
loses nothing.

### A `RawRepresentable` enum with an associated-value case gets **rawValue** equality, not structural

*2026-07-24.* `TMDbStatusCode` is a hand-rolled
`RawRepresentable, Equatable, Hashable` enum with an `.unknown(Int)` escape
hatch. The synthesised `==` is **not** structural: Swift derives it from
`rawValue`, so `.unknown(7) == .invalidAPIKey` is **`true`** (both have raw value
7) even though they are different cases. A test asserting they differ fails.

- This is coherent — equal raw values *should* be equal — but it is easy to
  assume case-identity semantics and write the opposite assertion.
- **Do it deliberately:** implement `==` and `hash(into:)` explicitly over
  `rawValue` and document the semantics, rather than relying on the synthesis.
  Keep construction funnelled through the classifying `init?(rawValue:)` so the
  `.unknown` case can only ever hold an *undocumented* value and the collision
  never arises in practice. See
  [ADR-0012](decisions/0012-structured-tmdberror-context.md).

### `NaturalLanguageSearchService` is not platform-gated — only its `TMDbClient` accessor is

*2026-06-23.* `.claude/docs/architecture.md` describes natural-language search
as "Apple-platforms only", which is easy to over-apply. In fact the **protocol** and all its types
(`SearchPlan`, `NaturalLanguageSearchResult`, `NaturalLanguageSearchError`,
`NaturalLanguageSearchAvailability`) only `import Foundation` — **no
`#if canImport(NaturalLanguage)` and no `@available`**. The gating lives solely on
the `TMDbClient.naturalLanguageSearch` *accessor* (and the on-device planner
implementation, e.g. `PersonNameExtracting`, `FoundationModelsSearchPlanGenerator`).
So code that merely conforms to or references the protocol/types (e.g. a mock)
compiles on Linux and must **not** be wrapped in `#if canImport(...)` —
over-gating would needlessly remove it off-Apple. Gate only the specific symbol
that actually imports `NaturalLanguage`/`FoundationModels`.

### A protocol-extension convenience that differs only by a default argument becomes the requirement's witness

*2026-08-07.* Default argument *values* are not part of a function's signature
for witness matching. So this, in a `public extension`, does not do what it looks
like it does:

```swift
protocol P { func f(x: URL?) async throws -> T }          // the requirement

public extension P {
    func f(x: URL? = nil) async throws -> T {             // SAME signature!
        try await f(x: x)                                 // calls *itself*
    }
}
```

The extension member has the same signature as the requirement, so it silently
becomes that requirement's **default implementation**. For any conformer that
omits `f(x:)`, the witness *is* this extension member, and the call recurses
until the stack overflows — where the author intended a compile error. In-package
conformers hide it (they all implement the method); it surfaces for a third-party
conformer, i.e. exactly the case a public protocol exists for.

Give the convenience a genuinely distinct signature instead:

```swift
public extension P {
    func f() async throws -> T { try await f(x: nil) }    // cannot be the witness
}
```

Call sites (`f()`) are unchanged, and omitting the requirement is now a compile
error.

**The idiom was repo-wide, not a one-off.** A census found **91 sites across 15
public protocols**. 37 had exactly one defaulted parameter and were fixed in
PR #410 by dropping it. The remaining **54 had 2–4 defaults**, and were fixed in
PR #459 (issue #431) by generating the **power set** of no-default overloads —
2ⁿ−1 per site, **306** in all — which keeps every existing call form compiling,
so it shipped as a *minor* rather than waiting for a major.

*2026-08-14.* Three things that sweep learned, none of which the original
framing anticipated:

- **A duplicate with ZERO defaults is the same hazard, and the worst kind.**
  `MovieService.releaseDates(forMovie:)` had a `public extension` twin with an
  identical signature whose body called itself; it had been in the tree since
  PR #259 and survived #410's sweep because the checker filtered on the default
  *count* being truthy. The failure class is "parameter list matches after
  erasing defaults" — and erasing *none* still matches.
- **Not every default is `nil`.** `TrendingService`'s `inTimeWindow` is a
  non-optional `TrendingTimeWindowFilterType = .day`, so a dropped-parameter
  rewrite must forward each parameter's own default expression; `nil` there does
  not even compile.
- **A defaulted helper is callable under every subset of its defaults**, so a
  collision scan comparing *declarations* under-reports. Trending's synchronous
  `allTrending(inTimeWindow:language:)` pagination helper overlaps **four**
  generated async call forms, not one.

`Scripts/check-defaulted-witnesses.py` now enforces four invariants rather than
an allowlist: no convenience may share a requirement's argument labels at any
default count; a not-yet-rewritten site must still carry exactly the defaults
recorded for it (which is what keeps the table honest while the tree can still
prove it); a rewritten site must expose its **whole** power set; and the census
is closed at `TOTAL_SITES`. The third is the one that matters most, because
every other gate is deletion-side: once a defaulted convenience is gone, nothing
else notices whether 7 replacements were written or 6, and a missing one is a
silent **source break** that passes lint, build, test and CI. A `SELF_TEST`
fixture keeps the detector, the default detection and the subset generator
exercised now that no witness remains in the tree — a *count* floor cannot do
that, since requirements and conveniences both stay non-zero when default
detection breaks.

It runs from `make lint` **and** as its own step in the CI `Lint` job: that job
invokes swiftlint and swiftformat directly rather than through `make`, so wiring
it only into the Makefile would have left it invisible to CI.

**The first census came out 17 short, and the reason generalises.** It grepped
the *protocol declaration* files. But `AccountService` and `PersonService` keep
their conveniences in a sibling `+Defaults.swift`, so the sweep silently missed
two whole protocols while looking complete. The sweep key here is the failure
class — *"a public-extension member whose parameter list matches a requirement's
after erasing defaults"* — which is a property of the pair, not of a file. Same
lesson as *Sweeping for a decode bug: sweep the failure class, not the property
name*, and the same shape as the `Company.Parent` miss: **enumerate by symbol
relationship, never by filename convention.**

**A conformer that omits the method is the only thing this can hurt, so the test
has to be shaped for that.** Every in-package type implements every requirement,
so nothing in `Sources` can reproduce it, and the *compile error* the fix
restores cannot be asserted from a test at all. What is testable is the other
half of the contract — that the convenience still forwards `nil` — and the
faithful conformers to drive it through are `TMDbTesting`'s mocks, which
implement requirements only and carry no default arguments. Hence
`Tests/TMDbTestingTests/Services/Conveniences/`, a target that imports through
the public API with no `@testable`.

### Growing a public protocol additively: extension defaults, and the `--Werror` deprecation trap

*2026-06-18.* Two traps when adding API to a **`public protocol`** (e.g.
`AccountService`) — see [ADR-0005](decisions/0005-authenticated-session-additive-overloads.md):

- **Adding a method as a protocol *requirement* is source-breaking** for every
  external type that conforms to the protocol (they suddenly lack an
  implementation). To add API non-breakingly, declare it as a **protocol-extension
  default**, never a new requirement.
  *Since [ADR-0030](decisions/0030-service-protocols-not-for-conformance.md)
  (20.0.0) this no longer applies to the 29 **service** protocols, which are not
  for outside conformance — a new endpoint may add a requirement in a minor, as
  long as its `TMDbTesting` mock gains it too. It still applies to `HTTPClient`,
  `ExternalLink` and the image-providing protocols.*
- **Deprecating a method the package calls internally fails the build.** The build
  runs `--Werror`, so a `@available(*, deprecated)` method that the library's own
  code still calls (e.g. `AccountService+Pagination` calling the base account
  methods) turns those internal call sites into deprecation-warning *errors*. To
  deprecate such a method you must migrate every in-`Sources` caller first — or, on
  a public protocol whose requirements can't be removed in a minor release anyway,
  simply don't deprecate (add the new form and document it as preferred).

### Renaming a method's *internal* parameter name is source- and ABI-compatible

*2026-06-18.* Renaming the **second** (internal) name in a parameter —
e.g. `func details(forMovie id: Movie.ID)` → `func details(forMovie movieID: Movie.ID)` —
is **not** a breaking change. Only the **external argument label** (`forMovie:`)
is part of the function's name and the protocol-conformance / override contract;
the internal name is implementation-local.

- Call sites are unchanged (`details(forMovie: 550)` either way).
- DocC symbol links are keyed on argument labels (`details(forMovie:language:)`),
  so they don't break.
- Conforming types need not match the internal name.

Consequence: standardising service parameter names needs **no major version bump
and no deprecation shims** — it only changes Xcode autocomplete placeholders and
the documented signature. (We initially mis-scoped the `<entity>ID` rename as
breaking; it isn't.) See [ADR-0004](decisions/0004-service-parameter-name-convention.md).

### Two typealiases over one underlying type make mock methods ambiguous

When adding a typealias, check for an existing one with the same underlying
type. Two typealiases resolving to the same type once coexisted here — a
`MediaListPageableList` alongside `MediaListSummaryPageableList`, both
`PageableListResult<MediaListSummary>` — and made the generated mock methods
ambiguous; the fix was to use the existing typealias rather than mint a
duplicate (the redundant one no longer exists in the tree).

## Networking

### `URL(string:)` on Apple platforms rejects almost nothing — probe before testing a rejection

*2026-07-24.* Trying to test the `TMDbAPIError.invalidURL` branch (thrown when
`URL(string: request.path)` returns `nil`), the only inputs that actually fail on
Apple Foundation are the **empty string** and a malformed bracketed host
(`"http://[bad/x"`). All of these **parse fine**: spaces, tabs, newlines, `NUL`,
emoji, invalid percent-escapes (`%zz`), `<>`, `\`, `^`, `|`.

- So on macOS/iOS that error path is effectively only reachable with an empty
  path — you cannot construct a "token-bearing invalid path" test case there.
- **swift-corelibs-foundation (Linux) parses more strictly**, so the
  branch is not dead code across the package's supported platforms — which is
  why the thrown path is still redacted.
- **Probe empirically** (a throwaway `swift script.swift` with the candidate
  strings) before writing any test that depends on `URL(string:)` returning
  `nil`; the behaviour changed with the swift-foundation rewrite and intuitions
  from older Foundation are wrong.
- **`URL(string:)` parses ordinary prose**, so "does this string look like a
  URL?" is not a usable test for anything: `URL(string: "The request timed
  out.")` is non-nil (percent-encoded to `The%20request%20timed%20out.`), and
  that is the literal `NSLocalizedDescription` of a real timeout. Key on the
  documented `userInfo` key instead of sniffing the value.
- **`URLComponents(string:)` is stricter than `URL(string:)`** and does reject
  the malformed bracketed host (`"http://[bad/x"`) as well as a raw space in
  the scheme or host. That makes it the input to reach a "the string could not
  be parsed" branch in a test — a raw space in the *path* or a `NUL` is
  accepted, so those do not work.

### What a `URLSession` failure actually puts in `userInfo` — four measured facts

*2026-08-20 (#469).* Redacting the credential out of `TMDbError.network`'s
payload meant reading a real transport error rather than an imagined one. All
four of these were measured on macOS 27, and three of them change the code:

- **`NSURLErrorFailingURLStringErrorKey` cannot be named.** It is deprecated
  from macOS 15.4 (*"Use NSURLErrorFailingURLErrorKey instead"*), and the
  package builds `-warnings-as-errors`, so referencing it **fails the build**.
  Its Swift-side alias `NSErrorFailingURLStringKey` is marked *unavailable*.
  Spell the key as the string literal `"NSErrorFailingURLStringKey"` — that is
  what the runtime populates, on Darwin and Linux alike.
  `NSURLErrorFailingURLErrorKey` is fine to name and equals
  `"NSErrorFailingURLKey"`.
- **The two task keys hold opaque `String`s, not `URLSessionTask`s.**
  `_NSURLErrorFailingURLSessionTaskErrorKey` is a string like
  `LocalDataTask <4B904CDB-…>.<1>`, and
  `_NSURLErrorRelatedURLSessionTaskErrorKey` is an array of the same. So there
  is **no route from an error's `userInfo` to the request's headers** — a
  bearer token in `Authorization` is not reachable from a caught error. Worth
  knowing because the opposite is a plausible-sounding security claim: it was
  raised as one during review and only measurement settled it.
- **The failing URL is absolute**, so its path starts `/3` or `/4`. Handing it
  to `EndpointPathRedactor` unstripped makes `segments[0]` the string `"3"`,
  the endpoint classifier match nothing, and the redaction a **silent no-op**
  — which a test fed a bare `/guest_session/…` path would never catch.
- **`NSUnderlyingError` is a real nested `NSError`** with a `userInfo` of its
  own (`_NSURLErrorNWResolutionReportKey`, `_NSURLErrorNWPathKey`, …). Any
  "scrub the values" pass over the top-level dictionary walks past it, which is
  why the redactor rebuilds from an allowlist instead
  ([ADR-0025](decisions/0025-redact-transport-error-payload.md)).

### `URLComponents.queryItems` corrupts a literal `%2B`; `percentEncodedQueryItems` does not

*2026-08-20 (#469).* Reading `URLComponents.queryItems` and assigning the same
value straight back is **not** a round-trip:

```text
…?api_key=SECRET&query=Star%2BWars%20II&language=en-GB
  → queryItems r/t:                query=Star+Wars%20II     ← %2B became +
  → percentEncodedQueryItems r/t:  query=Star%2BWars%20II   ← unchanged
```

The getter percent-decodes and the setter re-encodes, and `+` and `%2B` are not
interchangeable to a peer that decodes the query. Search requests routinely
carry `query=`, so rewriting one query item (here, blanking a credential) would
silently corrupt an unrelated search term beside it. Use
`percentEncodedQueryItems` for **both** the read and the write whenever you are
editing one item and must leave the others byte-identical. Same family as the
`percentEncodedPath` note above: the plain accessors are lossy views.

### Percent-encoding is not a traversal defence when the peer decodes first

*2026-08-13.* Encoding a `/` as `%2F` makes it inert **only if nothing downstream
decodes it**. TMDb's edge percent-decodes the whole path and *then* resolves
dot-segments, so `/3/credit/x%2F..%2F..%2Fmovie%2F550` reaches the `movie`
endpoint exactly as the unencoded form does — measured, see
[`tmdb-api-notes.md`](tmdb-api-notes.md) → *Path handling at the edge*. Against
such a peer the only defence is to **refuse to send** the request
([ADR-0022](decisions/0022-reject-traversal-capable-path-segments.md)), which is
what `URLPathSegmentValidator` now does.

Two Foundation behaviours make the client's own handling easy to get wrong, and
both still apply:

- The `URLComponents.path` **getter percent-decodes** (`%3F` → `?`, `%2F` → `/`).
  Reading it and re-assigning it therefore *undoes* the request builders'
  encoding — which is why the base path is now composed through
  `percentEncodedPath` instead.
- `URL(string:)` splits a **raw** `?` or `#` into the query/fragment components,
  so an unencoded caller value breaks out of the path client-side, before any
  server sees it. `TMDbAPIClient` rejects a parsed path carrying a query,
  fragment, scheme, host, userinfo or port for exactly this reason.

The rule to carry forward: encode at the interpolation site *and* validate what
you are about to send, then check the final serialised URL — not the intermediate
string — in a test.

### `URLComponents.percentEncodedPath`'s setter traps on a badly-encoded string

*2026-08-13.* Assigning an invalid percent-encoding to `percentEncodedPath` is a
**`fatalError`**, not a thrown error:

```text
Fatal error: Attempting to set percentEncodedPath with invalid characters
```

Reproduced with `c.percentEncodedPath = "/find/a%2"`. In a library that aborts the
host app, so it is strictly worse than the bug it might be fixing.

It is safe to assign a value **read back from a `URL(string:)`-parsed component**,
because Foundation fixes the string up during parsing — `"a b"` → `a%20b`,
`"100%"` → `100%25`, `"a%2"` → `a%252`, `"a%zz"` → `a%25zz`. `TMDbAPIClient`
relies on that, but does not *depend* on it: it rejects malformed escapes before
the setter runs, so the ordering is what keeps the trap unreachable rather than
the fix-up. Never assign a hand-built string to it.

### `String.contains("/")` compares grapheme clusters — a security check must not

*2026-08-13.* Swift's `String.contains(_:)` works on `Character`s, i.e. grapheme
clusters, so a separator followed by a combining mark is a **single Character**
and does not match:

```swift
"x/\u{0301}y".contains("/")                 // false
"x/\u{0301}y".unicodeScalars.contains("/")  // true
```

A peer parsing bytes still sees the separator, so any check deciding whether a
string is safe to send must compare `unicodeScalars`, not Characters. Found by
the `/deliver` security review of issue #421; `URLPathSegmentValidator` does its
whole comparison in one scalar pass for this reason.

### The in-memory cache contract is stated in four places

*2026-08-14 (#461).* Change what invalidates `CacheHTTPClient`'s cache and four
documents go stale together:

- `CacheConfiguration`'s type doc (`Domain/Models/CacheConfiguration.swift`)
- `TMDbConfiguration.cache`'s property doc
- `TMDb.docc/GettingStarted/CreatingTMDbClient.md`
- `TMDb.docc/HowTos/CachingResponses.md`

The first two are public API docs a consumer reads in Quick Help, so a stale one
promises *less* than the code delivers. `make ci` cannot catch the drift —
`build-docs` compiles DocC but has no idea whether the prose is true — so this is
a manual checklist, and correcting only one of the four actively **widens** the
divergence.

Three of them still said "POST or DELETE" long after `PUT` and the state-changing
`GET /4/list/{id}/clear` began routing through `performMutation`.

### Caching a credentialed response: the predicate is "needs a user", not "has a header"

*Rewritten 2026-08-07, when v4 lists made this real.* Both caches key on the URL
alone — `CacheHTTPClient` on `request.url.absoluteString`, and the process-wide
`URLCache` on the URL too. A v4 list read carries its user token in a **header**,
so two different users requesting one list send byte-identical URLs: a URL-keyed
cache would serve one user's private list to another.

The fix that looks obvious — bypass any request with an `Authorization` header —
is wrong, and it took a review to notice. A `TMDbClient(bearerToken:)` sends that
header on **every** request, including wholly public ones, because it is the
*application's* API Read Access Token. Keying on the header would disable
caching for every such client while protecting nothing.

So `HTTPRequest.isUserSpecific` is set by `TMDbAPIClient` — the only component
that sees a request *before* the client credential is applied, and can therefore
tell a per-call credential from the client's own. It covers all three user-scoped
mechanisms: a v4 access token, a v3 `session_id`, and a guest session.

Since #554 it also covers requests that *issue* a credential
(`/authentication/…`). Those need no user, so the predicate above missed them,
yet `GET /3/authentication/token/new` was cached and handed the same token to two
people signing in.

The v3 mechanisms matter for a different reason, which is easy to wave away: they
put the credential in the URL, so keys already differ per user and nothing
crosses between them. But the response is still one person's watchlist being
written to a cache that is process-wide and survives relaunch. *No cross-user
leak* is not the same as *safe to store*.

Both layers act on the flag, and both are needed: `CacheHTTPClient` bypasses,
and `URLSessionHTTPClientAdapter` routes through a second session with
`urlCache = nil`. A cache *policy* alone stops a stale read but not the write.
That second session copies the injected session's configuration rather than
building a fresh one — otherwise tests injecting a `MockURLProtocol` session
would silently reach the live network, and the bypass would be untestable.

### `waitsForConnectivity` outlasts `timeoutIntervalForRequest`

*2026-12-22 (#570).* With `waitsForConnectivity = true`, a `URLSession` task
with no usable network path does not fail, and the 30-second
`timeoutIntervalForRequest` does not rescue it: that timer starts only once
there is a connection. The bound is `timeoutIntervalForResource`, seven days by
default. Measured on the macOS CI runner: a request was still waiting after 45
seconds with a 30-second request timeout.

To reproduce "offline" without touching a machine's network, request a
documentation-only IPv6 literal such as `https://[2001:db8::1]/` on a host with
no IPv6 route. The path is unsatisfied, which is the state `URLSession` waits
on. swift-corelibs-foundation has no `waitsForConnectivity`, so Linux never
shows this.

### On Linux, a `URLSession` with a `URLCache` can crash when a request is cancelled

*2026-12-23 (#537).* `FoundationNetworking/TaskRegistry.swift:118: Fatal error:
Trying to access a behaviour for a task that in not in the registry` is a
swift-corelibs-foundation race, and it takes the whole process down.

With a `URLCache`, starting a task looks the request up on a background queue. A
`cancel()` that arrives before the reply waits with the start, and both are
released together: if the request finishes before the cancel is handled, the
cancel looks up a task that is no longer registered. Without a cache there is no
lookup and no gap. `release/6.1`, `release/6.2` and `main` all have the lookup.

- **`URLSessionConfiguration.default` has a cache on Linux too**
  (`URLCache.shared`), so "we don't set one" is not "there isn't one".
  `TMDbFactory` sets it to `nil`. Do the same for any session a Linux test
  cancels.
- The request has to finish almost at once: a mocked `URLProtocol`, or a refused
  connection. Both were reproduced; a live TMDb response was not.
- Dropping the cache costs nothing: corelibs never stores a response that has a
  `Vary` header, and TMDb's have one. Its cache key also **ignores the query
  string**, so a cache that did store them would mix up searches and languages.

## Swift concurrency

### Gate-driven interleaving tests: park inside the transport, open on every path

*2026-08-14 (#461).* Three traps when holding one request in flight with
`FetchGate` to pin down an ordering property (issue #423's cache-invalidation
race).

**The gate must sit inside the mocked transport**, not beside it. The barrier's
job is to prove the parked caller is already *past* the state it snapshotted
before fetching, and only a gate the caller reaches *by calling the transport*
establishes that happens-before edge. A gate anywhere else proves the task
started, which is a different and much weaker claim.

**Use an unstructured `Task`, never `async let`.** `async let` cancels *and then
awaits* its child at scope exit, and `FetchGate.wait()` parks on a bare
`withCheckedContinuation` that cancellation does not resume — so any `throw`
between starting the child and opening the gate hangs the suite instead of
failing it. For the same reason, reach `open()` on **every** path: capture the
intervening call as a `Result` instead of `try`-ing it.

**`waitUntilEntered` returns on expiry rather than throwing** — it records an
`Issue` and falls through. A caller that simply continues then hands the
*still-gated* slot to its next request, which parks with nobody left to open the
gate. Re-check `enteredCount` and bail out — opening the gate first — before
going on.

`.timeLimit` rescues none of these; see *`.timeLimit` does not rescue a task
parked on an unresumed continuation*. All three are ordering assumptions, so they
are invisible in a green run: each was found by reading, not by running.

### Return a generation from the same call that makes the decision it guards

*2026-08-14 (#461).* When a guard compares a snapshot taken before a suspension
point against a counter an invalidation bumps (ADR-0013's `generation` pattern,
now used by `APIConfigurationStore` and `ResponseCache`), take that snapshot from
the **same actor call** that makes the decision it guards —
`lookup(forKey:) -> (response:, generation:)`, not a separate
`currentGeneration()` accessor called afterwards.

Two calls leave a gap between "decided to fetch" and "captured the generation".
The gap is benign, but it has to be *argued* benign every time someone reads the
code; one call makes it atomic by construction and costs one fewer actor hop.

### Writing a `Task {}` body inside an actor: typed throws and the missing `await`

*2026-07-27 (#401).* Two compiler rules bite together when an actor stores an
unstructured `Task` and commits its result back to the actor (the memo in
`APIConfigurationStore`).

**Typed-throws `do`/`catch` inference does not apply inside a closure.** It works
in a function body, but in a `Task { }` or `group.addTask { }` body a bare
`catch` binds `any Error`:

```text
error: cannot convert value of type 'any Error' to expected argument type 'TMDbError'
```

Write the effect explicitly — `do throws(TMDbError) { … } catch { … }`. An
explicit closure signature (`Task { () async -> Result<…> in … }`) does **not**
fix it. And `catch let error as TMDbError` compiles but emits *"'as' test is
always true"*, which is fatal under `--Werror`. The alternative that also works
is extracting the `do`/`catch` into a plain `private func … async -> Result<…>`
and calling that from the `Task`.

**A `Task {}` capturing `self` inside an actor inherits that actor's isolation.**
So calling back into the actor from the task body must **omit** `await` — a
redundant one is `#UnnecessaryEffectMarker`, also fatal under `--Werror`. With
`[weak self]` the isolation is *not* inherited and `await self?.foo()` **is**
required. Strong `self` is usually what you want: the commit then happens in the
same actor-isolated, suspension-free region as the task's completion.

### Testing a memoising actor: a caller that *joins* is invisible to the mock

*2026-07-27 (#401).* When an actor de-duplicates concurrent work by sharing one
in-flight `Task`, only the **first** caller reaches the underlying mock or gate.
Every later caller awaits the existing handle and never touches the double — so
a `FetchGate`-style barrier cannot observe it, and a test that opens the gate and
then asserts on de-duplication is **flaky by construction**: if the shared fetch
commits first, the "joiner" starts its own fetch and the assertion fails.

- **Fix:** count arrivals on the actor itself — an internal counter incremented
  **before the first suspension point**, which is a true "has joined" signal —
  and poll it. Production cost is one `private(set) var` and one increment per
  entry point; the alternative is a test that asserts a guarantee it cannot
  actually observe.
- **Always bound such a barrier.** An unbounded `while x < n { await Task.yield() }`
  turns the very regression it guards into a **CI hang with no diagnostic**,
  which is strictly worse than a failed assertion. Give it a deadline and
  `Issue.record` on expiry.
- Both traps were found by code review *after* the tests were green, not by
  running them — they are ordering assumptions, not reproducible failures. One
  reviewer measured 0/65 reproductions including 25 under 12-way CPU load.

### Deterministically testing that cancellation is *forwarded* into an unstructured `Task`

*2026-06-18.* An unstructured `Task {}` does **not** inherit its parent's
cancellation. To forward it, await the child inside
`withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }`
(see the prefetch iterators, [ADR-0003](decisions/0003-opt-in-pagination-prefetch.md)).

Testing the forward is subtle: a naive test asserting the consumer throws
*something* passes even if the forward is dropped, because the iterator's
*pre-await* cancellation guard also throws. To prove the forward
actually fired:

> *Updated 2026-08-12 (#419/#433):* that pre-await guard is now
> `guard !Task.isCancelled else { throw TMDbError.cancelled }`, not
> `try Task.checkCancellation()`, so the two paths are no longer the *same*
> error type — the guard throws `TMDbError.cancelled` while a forwarded cancel
> surfaces whatever the page fetcher throws (`CancellationError` in these
> tests). That makes the confusion less likely but does not remove the need for
> the recorder below: the fetcher's error type is the test's own choice, so
> asserting on it still cannot prove *where* the cancellation came from.

- Have the awaited child fetcher **signal an `AsyncStream` before blocking** on
  `Task.sleep`, and `await` that signal in the test — so the consumer is provably
  parked **inside** `withTaskCancellationHandler` awaiting `task.value` (past the
  pre-await guard) before you `cancel()`.
- In the child's `catch` (the sleep throws only when the child itself is
  cancelled), record into an `actor` recorder and assert `wasCancelled`. That flag
  is reachable **only** via the forwarded `task.cancel()`, so it can't be set by
  the pre-await guard.
- The sleep duration is a **regression ceiling** (only reached if the forward is
  broken), not a happy-path wait — the happy path cancels in microseconds.

Drive such sequences directly via their `init(pageFetcher:)` with the `actor`
recorder — **never** `MockAPIClient` (it is `@unchecked Sendable` with
unsynchronised state and would data-race under concurrent fetches).

**Forwarding is not always right.** It is correct here because the prefetch task
has exactly **one** owner-awaiter. A task shared by **N** awaiters — such as the
configuration memo in [ADR-0013](decisions/0013-cached-image-url-resolver.md) —
must *not* forward, or one cancelled caller fails all the others. Check the
awaiter count before copying this pattern. But "don't forward" does **not** have
to mean "not cancellable" — see the next entry.

### Letting ONE awaiter of an N-awaiter shared task bail out

*2026-08-12.* The complement to the entry above. `Task.value` on a
`Task<_, Never>` is **not a cancellation point**, so awaiters joining a memoised
fetch that way are dragged to its completion — ~30s on a default URLSession
timeout, but **minutes** with retry enabled (`maxRetries: 3`, `maxDelay: 30s`).
The fix is *not* to forward cancellation into the shared task; it is to give each
awaiter its own exit:

```swift
let box = ResumeOnce<Result<Value, MyError>>()
let outcome = await withTaskCancellationHandler {
    await withCheckedContinuation { continuation in
        box.attach(continuation)              // runs in the actor's isolation
        Task { box.resume(await shared.value) }  // unstructured: no inherited cancel
    }
} onCancel: {
    box.resume(.failure(.cancelled))          // synchronous — no actor hop
}
```

Four things make this work, and each is load-bearing:

- **A lock, not an actor**, for the box. `onCancel` is a **synchronous**
  nonisolated closure — it cannot `await` a hop onto an actor. Hopping via
  `Task { await … }` instead makes cancellation delivery *race* the shared task's
  completion, which is precisely the "flaky by construction" shape this file
  warns about elsewhere. Same reasoning as `DataTaskBox` in
  `URLSessionHTTPClientAdapter`.
- **Resume outside the lock.** Resuming a continuation while holding the lock can
  re-enter the awaiting code on the same thread.
- **The box holds *either* the continuation *or* a pending value**, whichever
  arrives first, plus a `hasResumed` flag — because `onCancel` can fire *before*
  the continuation is installed. Latch the first pending value: without
  `if pendingValue == nil`, "first call wins" silently becomes "last wins".
  (`pendingValue == nil` needs no `Equatable` on `Value` — it binds the
  unconstrained `Optional` overload.)
- **The observer `Task` is unstructured**, so it does not inherit the awaiter's
  cancellation and the shared fetch still runs on and commits for everyone else.

Rejected alternatives, both worse: a **waiter registry** keyed on the actor
introduces a late-registration hang class (a waiter registered after its fetch
drained is never resumed) that `await task.value` cannot have, since it returns
immediately for an already-finished task; and **racing via `withTaskGroup`**
does not work at all, because the losing child awaiting `.value` is itself
uncancellable and the group awaits every child at scope exit.

**Test the box directly.** Driven only through the store, first-wins and
last-wins are indistinguishable — and the failure mode of a future edit is a
`SWIFT TASK CONTINUATION MISUSE` crash or a hang, not a red assertion. Also put
`.timeLimit` on any suite that exercises such a join: a lost continuation
otherwise burns the CI job's default timeout with no diagnostic.
See [ADR-0018](decisions/0018-cancellation-as-tmdberror-case.md).

### A local named after a stored property reads **uninitialised memory** inside its own initialiser

*2026-08-12 (#419/#433).* This compiles, passes every macOS test, and segfaults
on Linux:

```swift
private var continuation: CheckedContinuation<Value, Never>?   // stored property

func resume(_ value: Value) {
    let continuation: CheckedContinuation<Value, Never>? = lock.withLock {
        guard let continuation else { … return nil }   // ← NOT self.continuation
        self.continuation = nil
        return continuation                            // ← returns garbage
    }
}
```

Inside the closure that *initialises* the local, the bare name `continuation`
binds the **local being declared**, not the property — and at that point it holds
uninitialised stack memory. Definite-initialisation analysis does not catch it
through the closure, so there is no warning. The read is undefined behaviour:
on Darwin the stack garbage happened to be `nil`, so the `guard` took its `else`
branch and the code behaved perfectly; on Linux/aarch64 it was non-`nil`, so the
guard fell through and returned a bogus pointer, crashing in `swift_retain`
(`Bad pointer dereference at 0x107`).

- **Symptom to recognise:** a crash or hang *only* on Linux, in a function whose
  local shares a name with a stored property. The backtrace points at the
  `return` inside the `withLock`/closure, which "cannot" be reached.
- **Fix:** name the local something else (`waiting`, `attached`) **and**
  `self.`-qualify every property access in the closure. Renaming alone is enough
  for the compiler; the qualification is what stops it being reintroduced.
- **Why review missed it:** it is invisible in a diff — the code reads exactly
  like the correct version. `claude-review` explicitly approved the file. Only
  running it on a second platform found it.

**Corollary — a fully green `make ci` does not cover this.** `make ci` never
builds for Linux (see *`make ci` skips the Linux build*), so platform-dependent
UB is caught only by the CI jobs that run there — `build-test-linux`, and
`unit-test-timezones` for the unit suites. For any hand-rolled concurrency
primitive, run `make test-linux` **before** opening the PR: a blind CI
round-trip costs ~45 minutes *and* a manual force-cancel, because a hang wedges
the runner and ignores GitHub's cancel.

### `.timeLimit` does not rescue a task parked on an unresumed continuation

*2026-08-12 (#419/#433).* A Swift Testing `.timeLimit` trait cancels the test's
task — but a task suspended on a `CheckedContinuation` that is never resumed is
**not cancellable**, so the timeout itself blocks. Observed directly: 17 tests in
the neighbouring suites correctly recorded *"Time limit was exceeded: 60.000
seconds"*, while the suite holding the leaked continuation recorded **nothing at
all** and kept `swift test` alive indefinitely — the job then ignored both the
GitHub concurrency cancel and `gh run cancel`, and needed a `force-cancel`.

So `.timeLimit` is worth adding (it converts *slow* into *failed*, and it did
localise the blast radius here), but do not describe it as protection against a
lost continuation. The real backstops are a job-level `timeout-minutes`
(set on every `ci.yml` job that runs the toolchain since #435, and pinned by
`Scripts/tests/test_workflow_gates.py`) and testing the primitive directly so
the leak never ships. Note a job timeout may still need a `force-cancel` if the
hang wedges the runner, as above — it bounds the wait, it does not guarantee a
clean stop.

### `withCheckedContinuation`'s body runs in the enclosing actor's isolation

*2026-08-12.* Since Swift 5.10 `withCheckedContinuation` /
`withTaskCancellationHandler` take `isolation: isolated (any Actor)? = #isolation`,
and the body closure is non-`Sendable` and runs **synchronously on the caller's
executor**. Called from an actor-isolated method, the body is therefore
actor-isolated: registering state there cannot interleave with the actor's own
mutations, and no `await` is needed (adding one is an
`#UnnecessaryEffectMarker` error under `--Werror`). The repo already relied on
this in the test-only `FetchGate`. What it does *not* buy you is protection from
a **nonisolated** producer such as a cancellation handler — that still needs a
lock.

### Never add a retroactive `Sendable` conformance for a Foundation type on Linux

*2026-12-03 (#424).* On the Swift 6.1 floor, swift-corelibs-foundation already
declares `open class URLSession: NSObject, @unchecked Sendable` (and
`URLSessionConfiguration` likewise), and swift-foundation's `URL` is `Sendable`.
An `extension URLSession: @unchecked Sendable {}` in the package is therefore
redundant at best; at worst it leaks program-wide into every module a Linux
consumer links, and turns into a duplicate-conformance error under
`-warnings-as-errors` when the toolchain changes. If a corelibs type ever *is*
missing `Sendable`, scope the fix to the file that needs it
(`@preconcurrency import FoundationNetworking`, or a private `@unchecked
Sendable` box with its invariant documented, like `DataTaskBox`). To check what
a corelibs type declares, read its source on the matching
`swiftlang/swift-corelibs-foundation` `release/6.x` branch.

### Public enums are not implicitly `Sendable` — explicit conformance needed for `@Sendable` capture

*2026-06-18.* Adding auto-pagination over a service method captures that method's
non-page arguments into `PagedAsyncSequence`'s `@Sendable (Int) async throws -> …`
page-fetcher closure. The sort enums `FavouriteSort` / `WatchlistSort` /
`RatedSort` conformed only to `CustomStringConvertible`, so they were **not**
`Sendable` — implicit `Sendable` is only inferred for non-`public` types. The
build failed with *"capture of 'sortedBy' with non-Sendable type 'FavouriteSort?'
in a '@Sendable' closure"*.

- **Fix:** add explicit `: Sendable` to the enum (additive, non-breaking — their
  associated values, e.g. `Bool`, were already `Sendable`).
- **Lesson:** before wrapping a service method in any `@Sendable` closure
  (auto-pagination, `Task {}`, etc.), check that every captured **public** type is
  `Sendable`; don't assume a simple value enum already is.

**The inverse half, and it is a lint failure rather than a build failure**
(*2026-08-13, #452*): because that inference rule is "non-`public` types only", a
**non-public** type that declares `: Sendable` is redundantly annotated, and
swiftformat's `redundantSendable` rule fails `make lint` on it — *"Remove
redundant explicit Sendable conformance from non-public structs and enums."* So
the two halves point opposite ways and both are enforced: an internal nested type
(e.g. the `enum Kind` backing an extensible-struct vocabulary — see
[ADR-0021](decisions/0021-extensible-public-vocabularies.md)) must **omit**
`Sendable` and inherit it implicitly, while its enclosing `public` struct must
**declare** it. Declaring it on the internal type passes the build and then fails
the gate.
