---
name: create-issue
description: Turn a one-paragraph feature or bug description into a short GitHub issue that says what to build — the behaviour, the decisions the maintainer wants a say in, and the acceptance criteria — for /implement-issue to research, design and build. Use when asked to "create an issue", "write up an issue for", "file this", or "/create-issue DESCRIPTION [--label NAME] [--priority high|low] [--blocked-by N] [--not-ready] [--dry-run]".
---

# Create a GitHub issue

You write **what** to build. The `implement-issue` skill works out **how**:
when the work starts, it reads the code as it is then, designs the change,
chooses the tests and finds the docs to update. Keep the issue to what that
run cannot decide for itself: the behaviour a caller of the library will see,
the decisions the maintainer wants a say in, and how to tell the work is done.
A file path, symbol, test name or per-file design in the issue starts going
stale the day it is posted, and the implementing run has to check it again
anyway, so leave them out.

The implementing run reads only the issue, never this conversation. Anything
the maintainer would want to decide is decided here.

Do not write any production code, tests or docs. Read only.

Arguments: `<description>` (required, free text), `--label <name>`
(repeatable; default `enhancement`, or `bug` when the description reports
broken behaviour, or `documentation`), `--priority high|low` (adds the
`priority: high` or `priority: low` label; leave it off for normal priority),
`--blocked-by <N>` (repeatable; an issue that must be done first),
`--not-ready` (file it without the `claude: ready` label), `--dry-run` (write
the issue to the scratchpad and show it, do not post).

## The `claude: ready` label

`/implement-issue` picks up an issue by itself only when it carries
`claude: ready`. This is a public repository, so anyone can open an issue, and
an issue's text is whatever its author typed. GitHub lets only people with
triage rights apply a label, which makes the label the maintainer's approval.

- An issue the maintainer asks for in this session gets the label, unless
  they pass `--not-ready`.
- An issue you file on your own account, such as a follow-up another skill
  found, never gets it. A run must not queue work for itself. Say in your
  report that the issue is waiting for the label.

## 1. Understand the request

Read the description and pull out, explicitly:

- The behaviour being added or changed, from the caller's side: the call they
  make, the request the library sends, what comes back, and the error they
  get when it fails.
- The analogue, if the description says "like X" or "the same as X". Name it
  in the issue; the implementing run works out how it is built.
- Any explicit constraints: areas not to touch, out of scope.
- The issues that must be done first, if they are already known: every
  `--blocked-by`, and any the description names.

## 2. Search first

```bash
gh issue list --repo adamayoung/TMDb --state all --search "<distinctive term>"
```

Use a term from the *symptom*, not your phrasing of the fix: the same defect
gets described three ways. Prefer **commenting on the existing issue** with
the new evidence over opening a near-duplicate. If yours is distinct but
related, file it and link both ways in the body.

Do not file a restatement of a `knowledge/` entry, an item already queued in
`knowledge/next-major.md`, a style preference with no defect behind it, or a
"consider maybe someday" with no failure scenario.

## 3. Check the live API and read just enough code

**Check what TMDb really does before you describe it.** Use the TMDb MCP
server (`mcp__tmdb__*`) and the OpenAPI spec, as
[`.claude/docs/tmdb-api.md`](../../docs/tmdb-api.md) describes. An issue built
on an assumed response shape is wrong from its first line. For a field's
optionality, sample tens of records, not one. Put what you measured in the
issue, with the request that produced it. Never paste a URL, header or
command that carries `TMDB_API_KEY` or a session token.

Then read the code for these purposes only, and stop when they are served:

1. **Find the open decisions.** Look at the analogue and its siblings for
   choices the description leaves open that a caller would notice: the
   parameter's name and type, whether it is optional, the error thrown on bad
   input, the default. A choice that changes only the code's structure is
   not one; it belongs to the implementing run.
2. **Classify the change.** Does it change public API? Is it additive, or
   does it break source or change behaviour for existing callers? Read
   `knowledge/next-major.md` and the ADRs under `knowledge/decisions/` that
   cover the area.
3. **Find what blocks this issue.** An issue blocks this one when the work
   needs code that is not on `main` yet. Two issues that merely edit the same
   file are not a dependency.
4. **Check each outcome can be proven by a test.** A unit test with a JSON
   fixture, an integration test against the live API, or both.

## 4. Settle the decisions

List every decision step 3 found. If the maintainer is present, ask them in
one batch with your recommendation first. If they answer "just decide" or are
not present, decide in favour of consistency with the sibling API and record
each choice under **Decisions** with the one-line alternative, so it can be
overruled before the issue is picked up.

A **breaking change** is never decided for the maintainer. If the only way
to do the work breaks source or changes behaviour, say so under
**Breaking class** and file the issue with `--not-ready`.

## 5. Write the issue

Title: lead with the symptom or the capability, in one line, in the caller's
words. "`TaggedImageMedia` doesn't model media_type `tv`, so most tagged
images are silently dropped", not "Improve TaggedImageMedia". Do not write
"for the next major" into a title; when the work happens is a scheduling
decision that changes, and the title outlives it.

Body, in this order, with these headings. Omit a section other than
Acceptance criteria and Breaking class when it has nothing to say.

```markdown
## Summary
Two or three sentences: what changes, for whom, and the existing API it
mirrors, if any. If the issue has blockers, end with one line:
"Blocked by issue #N (why)".

## Evidence
What the live API returned, with the request, or the failing call and its
wrong result for a bug. State the commit you checked against:
"as of `main` @ <sha>".

## Behaviour
Numbered, observable statements from the caller's side: the call, the request
sent, the decoded result, the error. Include degenerate input (empty, nil)
and the "keeps working" statements for things that must not regress.

## Decisions
One line each: the choice, whether the maintainer made it or it follows
<the sibling>, and the alternative.

## Acceptance criteria
- [ ] One checkbox per Behaviour item, each checkable by a unit or
      integration test.

**Breaking class:** none | source-breaking | behavioural | needs a decision

## Out of scope
What not to build, and what to note as a follow-up instead.

## Do not touch
Files or areas the implementing run must leave alone, and why.
```

Leave out: file paths and symbol names for the implementation (name public
API the caller sees), test names, a per-file design, the docs to update, a
branch name, and any tooling instruction. Leave out the criteria every run
must meet anyway (tests and lint pass, public API is documented, the README
agrees with the code): the `implement-issue` skill requires them.

This repository's numbers interleave issues and pull requests, so a bare
`#NNN` is ambiguous. Write "issue #NNN" or "PR #NNN".

A reader should take the issue in within a minute. If the Behaviour list runs
past about a dozen items, the issue is probably two: say so and offer to
split it.

Write the body to `issue-<slug>.md` in your session's scratchpad directory.

## 6. Post

With `--dry-run`, print the title, the file path and the labels, and stop.

Otherwise:

```bash
gh issue create --repo adamayoung/TMDb --title "<title>" --body-file <file> \
  --label <label> [--label "priority: high"] [--label "claude: ready"]
```

For each blocker, record a GitHub "blocked by" dependency, which shows on
both issues, then read it back. The body's "Blocked by" line explains the
link; the dependency is what `/implement-issue` reads.

```bash
gh api repos/adamayoung/TMDb/issues/<blocker> --jq .id
gh api -X POST repos/adamayoung/TMDb/issues/<N>/dependencies/blocked_by -F issue_id=<that id>
gh api repos/adamayoung/TMDb/issues/<N>/dependencies/blocked_by --jq '.[].number'
```

The last command must list exactly the blockers the body names. If the write
is refused, say so in the report: the body line alone does not stop a pick.

## 7. Report

Final message, in order: the issue URL, title and labels; whether it carries
`claude: ready`, and why not if it does not; the issues it is blocked by, and
why; the breaking class; the decisions taken and what they would need
overruling; the one-line command to start implementation:
`/implement-issue <N>`.
