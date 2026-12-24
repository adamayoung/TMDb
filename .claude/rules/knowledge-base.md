---
paths:
  - "knowledge/**/*.md"
---

# Writing in `knowledge/`

[`knowledge/README.md`](../../knowledge/README.md) has the rules. The ones
that fail quietly:

- **Check the claim before writing it.** Run the command; call the API.
- **Rewrite or delete a stale entry. Never append "Update:" to it.**
- **Cite the PR, not the issue**, and say "issue 416" in words when the issue
  is the subject. Numbers interleave issues and pull requests here.
- **Keep `#416` off the start of a line.** The `markdownlint --fix` hook reads
  it as a heading and rewrites it to `# 416`.
- **An accepted ADR is not edited to change its decision.** Write a new one
  that supersedes it, take the number from `decisions/README.md`, and add the
  row there.
- A learning that implies work is an issue, not an entry.
