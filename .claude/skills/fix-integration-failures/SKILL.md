---
name: fix-integration-failures
description: Diagnose and fix a failing TMDb Integration workflow run that no open pull request owns — the weekly scheduled run, a manual run, or a failure on main. Re-runs a transient, or fixes real drift on a branch off main and opens a PR. Use for the Sunday Integration cron failure, or when a PR's Integration check fails on a test its diff does not touch.
---

# Fix Integration workflow failures

The **`Integration`** workflow (`.github/workflows/integration.yml`) runs the
live-API suite on pull requests, weekly on a schedule (Sunday 00:00 UTC) and
on manual dispatch. The scheduled run is a canary: no code changed, so a
failure means the live TMDb API changed, a test's assumed data went stale, or
a transient error hit. This skill takes such a failure from a red run to a
green `main`: diagnose it, then re-run a transient or fix the real cause on
a branch of its own and open a PR.

**Scope.** A failing Integration check on an open PR is `/watch-pr`'s, unless
the failing test is outside that PR's diff. That case is a problem on `main`
and comes here.

**Mode.** With `merge` in the arguments, merge the fix PR once it is green.
Otherwise stop at ready.

## Rules

1. **Never edit `main`.** A fix lands on a `fix/<slug>` branch cut from
   `origin/main`, through a PR.
2. **Diagnose before fixing**, and let the ranked cause choose the fix.
3. **Observe before you theorise.** The log says what broke. Only a live call
   says what the API returns today. A cause that claims the API changed shape,
   or that a test's baseline drifted, carries an `observed:` line naming the
   `mcp__tmdb__*` tool called and the shape that came back. Without one, the
   cause is `unverified`, and is never described as confirmed drift.
4. **Never publish a secret.** TMDb takes `api_key` as a query item, so a
   pasted `curl` or URL leaks it, and this analysis is posted on a public
   repository. An `observed:` line records the tool and the shape:
   `mcp__tmdb__movie_details(550) → runtime: Int, present`.
5. **Test-first for a real fix**, following `canon-tdd`.
6. **Do not paper over a regression.** If the cause is a library bug, fix it
   properly or stop and report. Never relax a test to hide it.

## 1. Find the failing run

```bash
gh run list --repo adamayoung/TMDb --workflow Integration --status failure --limit 5 \
  --json databaseId,event,headBranch,conclusion,createdAt,displayTitle
```

Prefer the most recent `schedule` or `workflow_dispatch` run on `main`. Note
its id and its `event`. No failing run: report that Integration is green and
stop.

## 2. Diagnose

Read the failed log (`gh run view <id> --log-failed`, or the path you were
handed), then the test, model and fixture it points at. The assertion
failures and error messages are near the end.

**The trigger sets the ranking.** On a `pull_request` run a regression in the
diff is a prime suspect: read `git diff origin/main...HEAD` for a changed
path, query item, model or decoder. On a scheduled run, or one on `main`,
nothing changed, so do not lead with a code bug. Then, most likely first:

1. **A TMDb backend change.** A field was added, removed, renamed or became
   nullable, breaking a model's `Decodable`. Call the endpoint with
   `mcp__tmdb__*` and record what came back.
2. **Stale assumed data.** The test asserts a live value (a title, count, id,
   date or ordering) that the API now returns differently. Fetch today's
   value and record it.
3. **A transient error**: HTTP 429, a timeout, a network failure. The job has
   a 30-minute limit, and a timed-out run still reports `failure`. A
   truncated log with no assertion failure points here. A live call cannot
   confirm this cause, so it carries no `observed:` line.

For a decode error, compare with the OpenAPI spec as
[`.claude/docs/tmdb-api.md`](../../docs/tmdb-api.md) describes. The spec is
about 3 MB of JSON on one line: never `cat`, `grep` or `Read` it whole.
Extract one endpoint with `jq`:

```bash
jq '.paths."/3/movie/{movie_id}".get.responses."200".content."application/json".schema.properties | keys[]' tmdb-openapi.json
```

Write the diagnosis as three short sections, under about 150 words:

- **Summary**: what failed, naming the suite and test.
- **Likely cause**: ranked, each of causes 1 and 2 with its `observed:` line
  or marked `unverified`, citing the status code or assertion from the log.
- **Suggested fix**: the model or fixture to update, the assertion to
  refresh, or the re-run.

## 3. Transient? Re-run first

For cause 3, re-run and wait:

```bash
gh run rerun <id> --repo adamayoung/TMDb --failed
gh run watch <id> --repo adamayoung/TMDb
```

Then read the run's conclusion again. Green: it was transient, so report and
stop, with no PR. Red in the same way: treat it as real and go on. The
integration client already retries 429 and 5xx with backoff, so a failure
that survives a re-run is usually drift.

If many unrelated suites fail fast, the API is down or throttled. That is an
outage, not something to fix: report it and wait.

## 4. Fix the cause on a branch off `main`

```bash
git fetch origin
git switch --no-track -c fix/<slug> origin/main
```

Never `git checkout main` first: in a linked worktree it fails, because
`main` is checked out elsewhere. If this session is in the middle of other
work, give the fix a worktree of its own
(`git worktree add .claude/worktrees/fix-<slug> -b fix/<slug> origin/main`)
so the other branch's checkout does not move.

Reproduce the failing suite (`swift test --filter <Suite>/<test>`), then:

- **Backend change**: fix the model, `CodingKeys` or decoder test-first. An
  `observed:` line is a one-line summary, not a response body, so fetch the
  real response with `mcp__tmdb__*`, build the fixture from it, and check the
  shape against the OpenAPI spec.
- **Stale data**: change the assertion to check behaviour, not a brittle
  exact value: non-empty, a stable property, `>= 1`. Match the pattern the
  sibling tests in the suite already use.
- **Library regression**: fix it properly, test-first. If that is not a
  quick, confident fix, stop and report.

One failing run can show several drifted assertions. Fix them in one PR, each
change minimal.

**The PR's own Integration check runs on Linux; the weekly run is on macOS.**
A failure in a suite that needs `NaturalLanguage` or `FoundationModels`, or
in Apple's `URLSession`, is not re-tested by the PR's check. For those, also
run the workflow on the fix branch on macOS once it is pushed:
`gh workflow run integration.yml --ref <branch> -f runner=macos`.

Verify with the touched integration suite, then the pre-PR gate: `make ci`,
or what [Without macOS](../../docs/tooling.md#without-macos) allows. Never
open a PR on a red gate.

## 5. Open the PR

Record anything durable the fix taught (a new response shape, a field that
turned out to be nullable) in `knowledge/tmdb-api-notes.md`, in the same PR.

Commit with a gitmoji subject (`🐛`, `✅` or `♻️` as fits), push, and open
the PR with the diagnosis in its body. Then follow it with `/watch-pr`, or
`/watch-pr merge` when this skill was given `merge`.

## 6. Report

The run that failed, the verdict (transient or real), what changed, with the
file and one line on why, or that a re-run cleared it, the PR's URL and
whether it merged, and anything left for the maintainer.

## Running headless

`integration-failure.yml` runs this skill on a CI runner when the scheduled
run fails. There is no MCP there and nobody to ask, so:

- The failing step's log is already at **`failure-log.txt`** in the
  workspace. Diagnose from it; do not download logs.
- **No live probe.** Write `observed: unavailable (headless)` and mark causes
  1 and 2 `unverified`. Do not fall back to `curl`: it would put the key in
  text that gets published.
- **Verify with a build and the targeted suite**
  (`swift build --build-tests`, then `swift test --filter <Suite>/<test>`),
  not the full `make ci`. The opened PR's own CI is the gate.
- **Open the PR with `git` and `gh` directly.** Then stop: do not watch it
  and do not merge it. A person reviews it.
- Write the three-section diagnosis to **`claude-analysis.md`**, and the PR's
  URL, if one was opened, on one line to **`pr-url.txt`**.
- For a transient, or a regression you should not fix unattended, open no
  PR. Explain in `claude-analysis.md`, so the alert issue carries it.

## Never

- Edit `.github/workflows/**` to force a check green.
- Force-push.
- Describe an `unverified` cause as confirmed.

Arguments: $ARGUMENTS
