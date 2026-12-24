# ADR-0032: An issue flow replaces the `/deliver` pipeline

- **Status:** Accepted (unreleased — tooling only, no library impact)
- **Date:** 2026-12-24
- **Deciders:** Adam Young
- **Supersedes:** [ADR-0015](0015-durable-deliver-run-state.md),
  [ADR-0016](0016-panel-jurors-and-workflows-directory.md),
  [ADR-0020](0020-review-knowledge-audit-tier.md),
  [ADR-0026](0026-unattended-selection-needs-an-author-check.md),
  [ADR-0027](0027-run-list-ordering-in-scripts.md),
  [ADR-0028](0028-selection-policy-as-a-token-of-mode.md)
- **Amends in part:** [ADR-0014](0014-subagent-model-tiers.md)

## Context

Between June and August 2026 the repository's Claude tooling grew into a
pipeline: `/deliver` conducting a dozen skills through twelve phases, juror
panels for unattended decisions, a run file in `.git/deliver/`, a triaged
project board with a computed run-list, four subagents, and two logs that fed
a scan proposing changes to the pipeline itself. By December it was 23 skills
and about 376 KB of instructions.

Three things were true of it:

- **It had stopped being used.** The last delivery it recorded was PR 504 on
  2026-08-24. The 34 pull requests merged from September to December were
  built without it.
- **It largely maintained itself.** By a count of pull request titles, about
  60 of the 136 merged from June to August that were not dependency bumps
  changed the tooling rather than the library, and ten of the twelve open
  tooling issues were defects in the pipeline's own machinery.
- **Its safety rested on prose.** Each mechanism existed to stop a failure
  the previous mechanism had made possible: a run file because the ledger did
  not survive a worktree, stamps because a rebase rewrote the run file's
  hashes, an author check because the run-list let an outsider's issue reach
  an unattended merge.

The maintainer's other project runs on two skills, `create-issue` and
`implement-issue`. That model was the starting point.

## Decision

We will replace the pipeline with an issue flow:

- **`/create-issue`** writes what to build. **`/implement-issue`** builds one
  issue: design, tests first, the pre-PR gate, a review in a fresh subagent,
  the PR. Both are single files with no run state outside git and GitHub.
- **A label is the approval.** `/implement-issue` picks up an issue by itself
  only when it carries `claude: ready`. GitHub lets only people with triage
  rights apply a label, so on a public repository the label cannot be forged
  by an issue's author, and a run never applies it to an issue it filed for
  itself. This carries forward ADR-0026's principle, that an unattended run
  must not read its authorisation from the work it selected, with one
  mechanism in place of an author check, a triage marker and a merge-mode
  backstop.
- **Labels carry the state** (`claude: in progress`, `claude: in review`),
  GitHub's "blocked by" dependencies carry ordering constraints, and
  `priority: high` / `priority: low` order the queue. The project board stays
  as the maintainer's view; no skill reads or writes it.
- **A breaking change stops for the maintainer**, as before.
- **Kept:** `canon-tdd`, `document-swift`, `cut-release`,
  `fix-integration-failures` (which now carries its own diagnosis), a short
  `watch-pr`, the `tooling-runner` agent, the edit hooks, the shared review
  spec `.github/CODE_REVIEW.md`, and all of `knowledge/` except the two
  pipeline logs.
- **Removed:** `/deliver` and its references, `implement-plan`,
  `review-plan`, `review-changes`, `capture-knowledge`, `review-knowledge`,
  `triage-issues`, `pr`, `review-pr-threads`, `fix-pr-checks`, both
  `diagnose-*` skills, the six build and test wrapper skills, the
  `code-reviewer`, `check-diagnoser` and `documentation-writer` agents,
  `.claude/workflows/`, the run-file and run-list scripts with their tests,
  `knowledge/delivery-retros.md`, `knowledge/skill-improvement-log.md` and
  `.github/ISSUE_FILING.md`. Git history is the archive.

Of ADR-0014, the shape-to-tier mapping stands where its subject survives: the
`tooling-runner` stays on Haiku, and the pre-push review runs on Opus. The
tiers it assigned to the removed agents and panels no longer apply.

## Consequences

- A session reads two short skills instead of a pipeline, and a rule lives in
  one file. There is nothing left that needs an anti-drift test to keep three
  copies of a list in step.
- Unattended selection is narrower. Nothing triages the backlog or computes
  an order across issues; the maintainer's label and priority are the queue.
  That is deliberate for a single-maintainer package where every public API
  change is a compatibility call.
- There is no plan-review panel and no rubric grader. The checks that remain
  are the ones with something behind them: tests, the `make ci` gate, a
  review by a subagent that did not write the code, CI, and the review on the
  PR.
- No retro is written per change, and nothing scans for recurring friction.
  A lesson about the tooling is raised in the run's report and decided by the
  maintainer.
- The flow was tried on issue 550 (PR 593) before the pipeline was removed.

## Alternatives considered

**Keep `/deliver` and fix its open issues.** Rejected: ten of the twelve were
defects in machinery that exists only to support the pipeline, and fixing
them adds more of it.

**Keep the pipeline beside the new flow.** Rejected. Two ways to do the same
work means every rule is stated twice, which is the drift the pipeline spent
most of its own issues on.

**Port the other repository's review-before-push hook.** Deferred. The skill
states the rule; a hook can follow if a push without a review is ever seen.
