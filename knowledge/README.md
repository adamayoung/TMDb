# Engineering Knowledge Base

Durable, project-specific knowledge for the TMDb Swift package — the things worth
remembering between tasks so they don't have to be re-learned or re-discovered.
This is **reference** material (why/what/gotcha), distinct from the
**imperative** how-to-work-here instructions: `CLAUDE.md` (the always-on core)
and the topic docs under `.claude/docs/` (imperative detail, read per area).
`CLAUDE.md` carries only a thin index into this directory; the detail lives
here and is read on demand.

## What goes where

| File | Contents |
| --- | --- |
| [`decisions/`](decisions/) | **ADRs** — Architecture Decision Records, one per decision, numbered + dated. Use for any non-obvious design choice and its rationale. |
| [`gotchas.md`](gotchas.md) | Implementation quirks, things that bit us, tooling traps, and anything that needed a web search / lookup to resolve. |
| [`tmdb-api-notes.md`](tmdb-api-notes.md) | Behaviours of the **live TMDb API** discovered while implementing (nullable/absent fields, undocumented quirks, response-shape surprises). |
| [`next-major.md`](next-major.md) | **Breaking-change backlog** — approved-in-principle changes waiting for a major version bump. Consulted when a `[X.0.0]` CHANGELOG section is opened (a sentinel there points here) and whenever a plan already contains a breaking change. |

## How to use it

- **Before solving a non-trivial problem**, skim the relevant file — the answer
  may already be here.
- **After learning something durable** (a gotcha, an API quirk, a decision),
  record it here in the same pull request as the change that taught it.
- Keep entries **concise and dated**. Link related entries and ADRs.
- **A trap that passes every gate also gets a rule.** When an entry describes
  a mistake that compiles, lints and tests green, add a line or two to the
  matching file in [`.claude/rules/`](../.claude/rules/), which loads by
  itself when a session opens a file in that area. The entry stays here as
  the explanation; the rule is the reminder.

## Writing an entry

Record only **durable, project-specific, non-obvious** facts. The test is
"would a future session waste time without this?"

- **Leave out** anything already in the code, `CLAUDE.md`, the topic docs
  under `.claude/docs/`, the DocC docs or git history; facts that mattered
  only to one task; and restatements of the obvious. A few high-signal entries
  beat a long dump, and recording nothing is a valid outcome.
- **Check the claim before writing it.** An entry that states a command's
  behaviour is tested by running the command; one that states what the API
  returns is tested against the live API.
- **A learning that implies work is an issue, not an entry.** `knowledge/`
  records what is *true*; an issue records what should *change*. "The decoder
  drops `tv` rows" is a defect to file. The two are not exclusive: a live-API
  quirk often earns a `tmdb-api-notes.md` line *and* an issue for the code
  that mishandles it. Cite the issue from the entry.
- **Cite the PR, not the issue.** A bare `#NNN` is ambiguous — this repo's
  numbers interleave issues and PRs (`#392` is the issue, `#397` the PR that
  closed it). An entry describing *work that was done* names the **PR**; name
  the issue only when the issue itself is the subject, and then say
  "issue #NNN" in words.
- **A count needs something that enforces it.** "54 sites still do X" goes
  stale silently as sites are fixed or regress, and the two cancel out. Prefer
  a committed check with an explicit set, wired into both `make lint` and CI
  (no workflow runs `make`); `Scripts/check-defaulted-witnesses.py` is the
  worked example. If a guard is not worth building, say in the entry that the
  number is an observation.
- **Where it goes:** gotchas and API notes get a `###` topic heading under
  the right `##` section, with the date and PR in the first line
  (`*2026-08-12 (#440).*`). A decision gets a new ADR from
  [`decisions/0000-template.md`](decisions/0000-template.md), numbered from
  the index in [`decisions/README.md`](decisions/README.md), with a row added
  there. A change deferred because it is breaking goes in `next-major.md`;
  check its status line still names the open major window when you add one.
- `knowledge/**` is linted by `make lint-markdown` and CI's `Lint Markdown`
  job: blank lines around headings, lists and fences, and a language on every
  fence.

## Maintenance & retention

The base is a **cache of currently-true facts, not an archive** — git history is
the archive. Keep it lean so a reader (or agent) finds the signal fast.

- **Curated reference** (`gotchas.md`, `tmdb-api-notes.md`) should *plateau*, not
  grow forever. **Retire entries that are no longer true:** when an upstream bug is
  fixed, a pinned version is lifted, the code is removed, or a quirk no longer
  reproduces, **delete** the entry (git preserves it). Describe the present, not
  the past.
- **Retire by citation, in the change that causes it.** Staleness is usually
  caused by the change in hand. When a branch touches `Makefile`,
  `Package.swift`, `Package.resolved`, `.github/workflows/` or `.claude/`,
  grep all of `knowledge/` for entries citing the file, its targets or its
  pinned values, and reconcile each: still true, leave it; partly true,
  rewrite it in the present tense; no longer true, delete it. **Never append
  an "Update:" or "Resolved in #NNN" note to a stale entry.** An entry that
  narrates its own history contradicts itself within weeks.
- **A stale entry whose code is wrong is not a docs edit.** When the
  documented invariant is right and the code stopped honouring it, file an
  issue and leave the entry stating the invariant, with the issue beside it.
- **ADRs** (`decisions/`) are one immutable file per decision — don't edit an
  Accepted ADR; **supersede** it with a new one that links back.
  [`decisions/README.md`](decisions/README.md) is the index: take the next
  number from it, and keep the Status column true (an unreleased `CHANGELOG`
  section is **not** a release — only a tag is). Correcting a stale status, a
  broken link, or a numbering error is not a change of mind and needs no
  supersession.
- **`next-major.md`** is a **queue, not a log** — an entry leaves it when the
  change ships or is rejected outright. It is read at release time, so an entry
  that lingers past a major bump is a bug in the process, not a backlog item.
- **Don't pre-split a file.** Split a section into its own file only when it
  genuinely dominates. **The entry headings are the index** — keep them
  grep-friendly so a reader can pull one entry without reading the whole file.

## Relationship to other stores

This repo base is the **canonical, shareable** record (committed, reviewed in
PRs, travels with the code). It is complementary to — not a replacement for — any
personal/cross-project notes. Put durable, project-specific facts here.
