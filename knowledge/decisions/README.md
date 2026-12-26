# Architecture Decision Records

One file per non-obvious design decision, with its rationale. Start from
[`0000-template.md`](0000-template.md).

**Numbering:** the next ADR takes the number after the highest in the table below
— check the table, not a directory listing, before naming a file. (Two ADRs were
once both numbered `0010`; the model-tier one was renumbered to `0014` by the
2026-07-28 audit. This index exists so that cannot recur.)

**Immutability:** an `Accepted` ADR is not edited to reflect a later change of
mind — write a new one and mark the old **Superseded by [ADR-XXXX]**, with a
forward link in the superseded file and a back link in the new one. Correcting a
factual error, a stale status, or a broken link is *not* a change of mind and is
always fair game. **A dated addendum is also fair game, within one boundary**:
it may *extend or harden* the recorded decision (a new mechanism serving the
same choice, evidence that firmed it up, an implementation route the original
left open) but must not *reverse* any part of it — the moment an addendum would
change what was decided, it is a new ADR that supersedes or amends the old one.
ADR-0014, ADR-0015 and ADR-0016 all carry addenda of this extending kind; this
paragraph is what sanctions them.

## Index

| # | Decision | Date | Status |
| --- | --- | --- | --- |
| [0001](0001-error-mapping-api-client.md) | Centralise API error mapping in an `ErrorMappingAPIClient` decorator | 2024 | Accepted (shipped in 18.0.0) |
| [0002](0002-changes-auto-pagination-adapter.md) | Auto-pagination for Changes adapts `ChangedIDCollection`, excludes detail endpoints | 2026-06-18 | Accepted |
| [0003](0003-opt-in-pagination-prefetch.md) | Opt-in next-page prefetch holds an unstructured `Task` on a value-type iterator | 2026-06-18 | Accepted |
| [0004](0004-service-parameter-name-convention.md) | Service method parameter-name convention (`<entity>ID`) | 2026-06-18 | Accepted |
| [0005](0005-authenticated-session-additive-overloads.md) | `AuthenticatedSession` via additive extension overloads | 2026-06-18 | Accepted |
| [0006](0006-tmdbtesting-public-target.md) | Ship a public `TMDbTesting` target (spy+stub mocks + real-data samples) | 2026-06-23 | Accepted (amended in part by [0010](0010-tmdb-intelligence-product.md)) |
| [0007](0007-document-existing-response-caching.md) | Document existing response caching instead of building a custom on-disk cache | 2026-06-24 | Accepted |
| [0008](0008-percent-encode-url-path-segments.md) | Percent-encode user-supplied URL path segments with the RFC 3986 unreserved set | 2026-06-24 | Accepted (amended in part by [0022](0022-reject-traversal-capable-path-segments.md)) |
| [0009](0009-github-mcp-over-gh-cli.md) | Use the GitHub MCP (not the `gh` CLI) in the local skills | 2026-06-25 | Accepted |
| [0010](0010-tmdb-intelligence-product.md) | Extract on-device intelligence into a `TMDbIntelligence` product | 2026-07-06 | Accepted (shipped in 19.0.0) |
| [0011](0011-duration-for-runtime.md) | Represent runtimes as `Duration`, bridging integer minutes at the wire boundary | 2026-07-24 | Accepted (shipped in 19.0.0) |
| [0012](0012-structured-tmdberror-context.md) | Enrich `TMDbError` with structured context | 2026-07-24 | Accepted (shipped in 19.0.0) |
| [0013](0013-cached-image-url-resolver.md) | Cache the image configuration in an actor behind `client.images` | 2026-07-27 | Accepted (shipped in 19.0.0; one consequence superseded by [0018](0018-cancellation-as-tmdberror-case.md)) |
| [0014](0014-subagent-model-tiers.md) | Model-tier policy for skills and subagents | 2026-07-06 | Accepted (amended in part by [0032](0032-issue-flow-replaces-deliver.md)) |
| [0015](0015-durable-deliver-run-state.md) | Durable `/deliver` run state in `.git/deliver/` | 2026-07-29 | Superseded by [0032](0032-issue-flow-replaces-deliver.md) |
| [0016](0016-panel-jurors-and-workflows-directory.md) | Auto-mode panel as three independent jurors, in `.claude/workflows/` | 2026-07-29 | Superseded by [0032](0032-issue-flow-replaces-deliver.md) |
| [0017](0017-v4-api-client.md) | A third `TMDbAPIClient` instance for the v4 API | 2026-08-07 | Accepted (shipped in 20.0.0) |
| [0018](0018-cancellation-as-tmdberror-case.md) | Surface task cancellation as `TMDbError.cancelled` | 2026-08-12 | Accepted (shipped in 20.0.0) |
| [0019](0019-decode-tolerance-policy.md) | One decode-tolerance policy: skip an unmodelled `media_type`, stay loud otherwise | 2026-08-12 | Accepted (shipped in 20.0.0) |
| [0020](0020-review-knowledge-audit-tier.md) | `/review-knowledge` audits on Opus; cross-examination stays on Fable | 2026-08-13 | Superseded by [0032](0032-issue-flow-replaces-deliver.md) |
| [0021](0021-extensible-public-vocabularies.md) | Three shapes for a growable public vocabulary | 2026-08-13 | Accepted (shipped in 20.0.0) |
| [0022](0022-reject-traversal-capable-path-segments.md) | Reject traversal-capable path segments at the `TMDbAPIClient` choke point | 2026-08-13 | Accepted (shipped in 20.0.0) |
| [0023](0023-python-strict-parser-for-fixture-hygiene.md) | Enforce fixture hygiene with an independent strict parser, not a Swift test | 2026-08-14 | Accepted (unreleased — tooling only) |
| [0024](0024-two-way-witness-guard.md) | Keep the defaulted-witness guard, as a two-way completeness oracle | 2026-08-14 | Accepted (shipped in 20.0.0) |
| [0025](0025-redact-transport-error-payload.md) | Redact the transport error carried by `TMDbError.network` | 2026-08-20 | Accepted (shipped in 20.0.0) |
| [0026](0026-unattended-selection-needs-an-author-check.md) | An unattended run must not read its authorisation from the work it selected | 2026-08-20 | Superseded by [0032](0032-issue-flow-replaces-deliver.md) |
| [0027](0027-run-list-ordering-in-scripts.md) | Compute the triage run-list in `Scripts/`, not in a workflow | 2026-08-20 | Superseded by [0032](0032-issue-flow-replaces-deliver.md) |
| [0028](0028-selection-policy-as-a-token-of-mode.md) | A selection policy is a token of `mode`, not a field beside it | 2026-08-20 | Superseded by [0032](0032-issue-flow-replaces-deliver.md) |
| [0029](0029-day-precision-dates-at-gmt.md) | Day-precision dates are interpreted at GMT | 2026-08-18 | Accepted (shipped in 20.0.0) |
| [0030](0030-service-protocols-not-for-conformance.md) | Service protocols are not for conformance outside the testing libraries | 2026-08-18 | Accepted (shipped in 20.0.0) |
| [0031](0031-one-type-per-server-vocabulary.md) | One public type per TMDb vocabulary, with a decode-only `unknown` | 2026-12-03 | Accepted (shipped in 20.0.0) |
| [0032](0032-issue-flow-replaces-deliver.md) | An issue flow replaces the `/deliver` pipeline | 2026-12-24 | Accepted (unreleased — tooling only) |
| [0033](0033-rank-title-matches-by-votes.md) | Rank a typed title's search results by title match and vote count | 2026-12-25 | Accepted (in 21.0.0, unreleased) |
| [0034](0034-prompt-shape-before-name-recognition.md) | Read a name from the prompt's shape before using name recognition | 2026-12-25 | Accepted (in 21.0.0, unreleased) |
| [0035](0035-similar-titles-across-kinds.md) | Answer "shows like Inception" with a discover query | 2026-12-25 | Accepted (in 21.0.0, unreleased) |
| [0036](0036-weigh-person-title-and-studio.md) | Weigh a person, a title and a studio against each other by how well known they are | 2026-12-25 | Accepted (in 21.0.0, unreleased) |
| [0037](0037-credits-decide-a-film-makers-films.md) | Check a film-maker's discover results against the jobs in their own credits | 2026-12-26 | Accepted (in 21.0.0, unreleased) |
| [0038](0038-genre-prompts-without-a-model.md) | Plan genre prompts by rule when every word is understood | 2026-12-26 | Accepted (in 21.0.0, unreleased; amended by 0041) |
| [0039](0039-a-job-for-each-person.md) | Name the people with a job in a list of their own on `SearchPlan` | 2026-12-26 | Accepted (in 21.0.0, unreleased; splitting superseded by 0041) |
| [0040](0040-years-counted-from-the-current-one.md) | One date case for years counted from the current one | 2026-12-26 | Accepted (in 21.0.0, unreleased) |
| [0041](0041-read-every-part-of-a-prompt.md) | Read every part of a search prompt with one reader | 2026-12-26 | Accepted (in 21.1.0, unreleased) |

> **Keep the Status column true.** "In X, unreleased" becomes "shipped in X" when
> X is **tagged** — a `CHANGELOG.md` section is not a release. For breaking changes
> still waiting on a major bump, see [`../next-major.md`](../next-major.md), which
> the release process reads.
