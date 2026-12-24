# Development Workflow

> Topic doc referenced from [`CLAUDE.md`](../../CLAUDE.md). Read before
> implementing an issue, filing one, reviewing, or opening a PR. The hard
> gates themselves (branching, the pre-PR gate) are stated in `CLAUDE.md`;
> this doc carries the detail.

## From Issue to Pull Request

Work is tracked as GitHub issues and built one issue at a time:

1. **`/create-issue <description>`** writes a short issue that says *what* to
   build: the behaviour a caller will see, the decisions the maintainer wants
   a say in, and the acceptance criteria. It checks the live API first and
   leaves the design to the run that builds it.
2. **The maintainer labels it `claude: ready`.** That label is the approval.
   This is a public repository, so an issue's text is whatever its author
   typed, and only people with triage rights can apply a label.
3. **`/implement-issue [n]`** builds one issue end to end: it reads the issue
   as the spec, posts its design on the issue, works test-first, runs the
   pre-PR gate, reviews the unpushed branch in a fresh subagent, fixes what
   the review finds, opens the PR and watches it to ready. With no number it
   takes the next `claude: ready` issue. On a Mac it works in a git worktree
   under `.claude/worktrees/`, so the main checkout stays free.

A change with no issue behind it (a typo, a dependency bump, a fix the
maintainer asks for in the session) follows the same rules without the issue
steps: a branch off `origin/main`, tests first, the pre-PR gate, a PR.

## Labels

| Label | Meaning | Set by |
| --- | --- | --- |
| `claude: ready` | The maintainer approved this issue for `/implement-issue` to pick up | the maintainer, or `/create-issue` when the maintainer asked for the issue in that session |
| `claude: in progress` | A run is building it | `/implement-issue`, when it starts |
| `claude: in review` | Its PR is open | `/implement-issue`, when the PR opens; removed after the merge |
| `priority: high`, `priority: low` | Order within the ready queue; unlabelled is normal | the maintainer, or `/create-issue --priority` |

An issue that one must wait for is recorded as a GitHub "blocked by"
dependency, which `/implement-issue` reads before picking.

The `TMDb` project board is the maintainer's view. No skill reads or writes
it; the labels carry the state.

## Skills

- **`/create-issue`**, **`/implement-issue`**: the flow above.
- **`/watch-pr [n] [merge]`**: take an open PR to ready: required checks,
  review comments, branch up to date. Merges only when asked.
- **`canon-tdd`**: the test-first loop every behaviour change follows.
- **`document-swift`**: the DocC conventions for public API.
- **`/fix-integration-failures`**: diagnose and fix a failing `Integration`
  run that no open PR owns.
- **`/cut-release`**: work out the next version, do the pre-tag housekeeping,
  draft the notes, tag and publish. It stops for approval before anything is
  tagged.

One agent backs them: **`tooling-runner`** (Haiku) runs a single build or
test target and returns a summary, keeping the log out of context.

## Filing Work You Are Not Doing

Work discovered but not done is **filed**, never left in a transcript. File
it with `/create-issue` when all three hold:

1. It is real: a defect, a gap, or a decision somebody has to make.
2. It is out of scope for the change in hand. In scope means fix it.
3. It would otherwise be lost: it is not already in `knowledge/`, an ADR,
   `knowledge/next-major.md` or an open issue.

An issue a run files on its own account never gets `claude: ready`. A run
must not queue work for itself; the maintainer decides whether it is picked
up. A learning that implies work is an issue, not a `knowledge/` entry:
`knowledge/` records what is true, an issue records what should change.

This repository's numbers interleave issues and pull requests, so a bare
`#NNN` is ambiguous. Write "issue #NNN" or "PR #NNN" in issues and notes.

## Code Review

One spec, [`.github/CODE_REVIEW.md`](../../.github/CODE_REVIEW.md), is shared
by both reviews:

- **Before the push**, `/implement-issue` runs the built-in `/code-review` in
  a fresh subagent that did not write the code, and fixes what holds up.
- **On the PR**, the Claude review in GitHub Actions
  (`.github/workflows/claude.yml`) runs when the change touches `**/*.swift`.
  It posts inline threads for Critical and High findings and a summary
  comment for the rest. Read both before merging.

## Completion Checklist

Iterate with single targets while you work (`make format`, `make lint`, a
scoped `swift test --filter`, or the `tooling-runner` agent for a full build
or suite). Then the **pre-PR gate** must pass before pushing or opening a PR:

- **`make ci`, once.** It runs lint, markdown lint, both test suites, the
  release build and the docs build, so do not run those again just before it.
  The live integration suite is deliberately serialised, and re-running it is
  the largest avoidable cost in a change.
- **The docs and config narrowing.** A branch that changes no `*.swift`,
  `Makefile`, `Package.swift`, `Package.resolved`, `.github/workflows/**` or
  `Tests/TMDbTests/Resources/**` (JSON fixtures are a build input of
  `TMDbTests`) runs `make lint && make lint-markdown && make build-docs`
  instead, and may drop `build-docs` when no `*.docc/**` file changed.

Narrowed is not skipped: one of the two runs and is green first. Where macOS
is not available, follow [Without macOS](tooling.md#without-macos) and say in
the PR which checks were left to CI.

**`make ci` cannot check the narrative prose in `README.md`.** `make lint`
gates the Swift code samples (`check-prose-call-forms.py`) and the
`.package(from:)` version (`check-readme-version.py`), but feature lists,
service tables and described behaviour go through no gate. When public API
changes, keep that prose in step by hand.

Before the gate, read your own diff: remove dead and debug code, confirm each
public declaration has an accurate `///`, and add the `CHANGELOG.md` entry
under `[Unreleased]` for anything a user of the package can see.

## Opening a Pull Request

- Rebase onto `origin/main` before the first push, so the branch needs no
  force-push later.
- The title starts with a gitmoji: ✨ feature, 🐛 fix, 📝 docs, ♻️ refactor,
  ✅ tests, 🔧 configuration, ⚡️ performance, 👷 CI.
- The body says what changed and why, how it was verified (which gate, the
  test counts, anything left to CI), and carries `Closes #<n>` on its own
  line when an issue is behind it. That keyword is what closes the issue on
  merge.
- `main`'s ruleset requires the branch to be up to date and eight checks to
  pass; `/watch-pr` reads the list live. The repository squash-merges and
  deletes the branch on merge.

GitHub access goes through the **GitHub MCP** (`mcp__github__*`) where it is
mounted, with `gh` as the fallback and for what the MCP cannot do (a blocking
wait on CI, headless Actions runs). The registration command and the
`gh`-only exceptions are in
[ADR-0009](../../knowledge/decisions/0009-github-mcp-over-gh-cli.md).

## When a Check Fails

A CI failure on a PR is almost always caused by the change: start from the
diff. Every build step treats warnings as errors. Read the failing step's
log (`gh run view <id> --log-failed`), then reproduce with the matching
command before calling anything fixed.

| Failing check | Reproduce | Usual cause |
| --- | --- | --- |
| `Lint` | `make lint`; one gate alone with `python3 Scripts/<name>.py` | A style violation (`make format` fixes most), or one of the `Scripts/check-*.py` gates naming a real defect: a stale fixture, a code sample calling a method that does not exist, a method missing from its DocC page. `make format` does not fix those; fix what the script names. `superfluous_disable_command` on code you did not touch means your `swiftlint` is not the pinned version |
| `Lint Markdown` | `make lint-markdown` | A fence with no language (MD040) or a missing blank line around a fence or list (MD031, MD032). Line length (MD013) is off |
| `Build and Test` (build) | `make build-tests`, `make build-release` | A compile error, or a warning promoted to one. A failure only in the release build is usually a `@testable` or `#if DEBUG` dependency |
| `Build and Test` (test) | `make test`, or `swift test --filter "Suite/test"` | Changed behaviour the test still describes the old way, or a JSON fixture that no longer matches its model (`keyNotFound`, `valueNotFound`, `typeMismatch`) |
| `Build Platforms and Docs` (a platform step) | Xcode, the **TMDb** scheme against that simulator | A symbol unavailable on that platform: a missing `@available` or `#if canImport(...)`. These steps use `xcodebuild`, so a green `make build` does not clear them. Read every red step, not only the first |
| `Build Platforms and Docs` (docs) | `make build-docs` | A symbol link that does not resolve, a misnamed `- Parameter`, or a catalog page naming a renamed symbol |
| `Build and Test (Linux)` | `make build-linux`, `make test-linux` | An Apple-only API reached Linux without `#if canImport(...)`, or a Foundation difference. Prefer the portable API (`Date.ParseStrategy`, not `DateFormatter`) |
| `Test (<timezone>)` | `TZ=Pacific/Auckland make test` | A date assertion that depends on the machine's time zone. Pin the calendar and zone (GMT for day-precision dates) |
| `Integration Test` | `make integration-test`, or one suite with `swift test --filter` | On a PR, weigh the diff against live-API drift. A failing test the diff does not touch is `/fix-integration-failures`' job, on a branch of its own |

A job cancelled with "The job was not acquired by Runner" never ran. That is
the runner pool, not the code: re-run the failed jobs once the run completes.

## Recording What Was Learned

Durable, non-obvious, project-specific facts go in
[`knowledge/`](../../knowledge/README.md), in the same PR as the change that
taught them. Its README says what goes where and how entries are kept true.
Check a claim before writing it down: a note that states a command's
behaviour is tested by running the command.

## Self-Healing Integration

The weekly scheduled `Integration` run (Sunday 00:00 UTC) is watched by
[`.github/workflows/integration-failure.yml`](../../.github/workflows/integration-failure.yml),
which runs `/fix-integration-failures` headless on a failure: it diagnoses,
fixes real drift on a branch off `main`, opens a **PR for review** (it never
merges), and files or updates a tracking issue. Headless, the skill verifies
with the targeted suite rather than the full `make ci`; the PR's own CI is
the gate.
