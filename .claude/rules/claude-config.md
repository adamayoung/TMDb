---
paths:
  - ".claude/**"
  - "CLAUDE.md"
  - ".github/CODE_REVIEW.md"
---

# Changing the Claude setup

**The session does not run what you just edited.** Skills, agents and rules
load from the main checkout when a session starts. A change on a branch, or
in a worktree, takes effect after it merges and a new session begins, so it
cannot be tried out before the merge. Verify by reading, and say so in the
PR. A new agent type is the exception: the session that wrote the file can
spawn it at once, and no other session can. An unrecognised `subagent_type`
does not error; it starts a plain general-purpose agent.

**State a rule once.** A rule written in two files drifts, and the reader
picks the copy. Put it in one place and point at it. After changing a rule,
grep `.claude/`, `CLAUDE.md` and `.github/` for the old wording.

**Prefer something that enforces a rule to prose that states it**: a hook, a
`Scripts/check-*.py` gate wired into `make lint` and CI, or an agent's
`disallowedTools`.

**These files are linted.** `.claude/**/*.md` is in `make lint-markdown` and
CI's `Lint Markdown` job: a language on every fence, blank lines around
fences and lists. A `PostToolUse` hook also runs `markdownlint --fix` after
every edit, and it turns a line that starts with `#416` into a heading, so
keep an issue reference off the start of a line.

A change to how work is done here is the maintainer's decision. Outside a
task that asks for it, propose the change in your report; do not make it.
