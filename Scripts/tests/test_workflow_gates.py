#!/usr/bin/env python3
"""Anti-drift tests for the workflows' cache keys and change gates (issue #448).

There is no module under test. What can rot here is *GitHub Actions configuration*,
and it rots in two specific ways this repo has already been bitten by.

**1. A cache key that degrades to a constant.** `hashFiles(glob)` returns the empty
string when the glob matches nothing — it does not error. Three keys hashed
`'**/Package.resolved'`, a file that is `.gitignore`d and has never been tracked, so
each key collapsed to a constant (`macOS-swift-`, `macOS-docs-`) that was *byte-identical
to its own `restore-keys` prefix*. `actions/cache` skips the save on an exact
primary-key hit, so those caches were written once and never refreshed: measured
2026-08-21, `macOS-swift-` on `refs/heads/main` was created 2026-04-26 and had not been
re-saved in 117 days. `knowledge/gotchas.md` records the mechanism and the rule this
file makes executable — *sanity-check any computed key against its degenerate value
before trusting it*.

`evaluate()` below IS that rule as code: it substitutes `hashFiles(g) -> ''` for any
glob matching no tracked file, and the tests then assert a hash survives.

**2. A change gate that silently stops gating.** `ci.yml`'s three build jobs are
`if: always()` at job level with every real step gated on `needs.changes.outputs.swift`,
and a job that runs and skips every step reports **success**, which the `ci` aggregate
rightly accepts. Over-pruning the `swift` paths filter would
therefore turn the build matrix off while the required check stayed green. And every
step in the `Lint` job — *including `Checkout`* — is gated on that same output, so a
step gated on any other filter key runs with no repository on disk (PR #476).

Two conventions carried from the sibling suites, both load-bearing:

**Enumerate with `git ls-files`, never a filesystem glob.** `.claude/worktrees/` is
gitignored but present on disk and holds a complete second copy of every file asserted
on here — one per in-flight `/deliver` run. A filesystem walk would read other branches'
checkouts: red locally, green in CI, non-deterministically.

**Every test carries a floor.** A parser that silently reaches a step but not its
values would leave most tests iterating an empty set and passing vacuously — the
*False green* family. `test_discovers_the_expected_cache_steps` and
`test_extracts_the_expected_gate_inventory` pin the exact extracted values, so a
scanner that stops reading block scalars goes red rather than quietly green.
"""

from __future__ import annotations

import os
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
WORKFLOW_DIR = ".github/workflows"

EXPRESSION = re.compile(r"\$\{\{\s*(.*?)\s*\}\}")
# Accepts the multi-argument and whitespace-padded forms too — `hashFiles('a', 'b')`
# is valid and hashes the union. A single-argument-only pattern would not match it,
# so `evaluate()` would treat a real hash as an opaque placeholder and the
# degenerate-key test would go red for the wrong reason.
HASHFILES = re.compile(r"^hashFiles\(\s*(.+?)\s*\)$")
HASHFILES_ARG = re.compile(r"'([^']+)'")
OUTPUT_REF = re.compile(r"needs\.changes\.outputs\.([A-Za-z0-9_-]+)")


def _run(*args: str) -> str:
    return subprocess.run(
        args, cwd=ROOT, check=True, capture_output=True, text=True
    ).stdout


def tracked_files() -> frozenset[str]:
    """Every path in the tracked tree, which is what a fresh checkout contains."""
    out = _run("git", "ls-files", "-z")
    return frozenset(p for p in out.split("\0") if p)


def _glob_to_regex(pattern: str) -> re.Pattern[str]:
    """Translate an Actions path glob to a regex.

    Only the constructs these workflows actually use: `**` across directories, `*`
    within a segment, and literal text. Deliberately small — a general globber would
    be more code than the thing under test.
    """
    out = []
    i = 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out.append("(?:.*/)?")
            i += 3
        elif pattern.startswith("**", i):
            out.append(".*")
            i += 2
        elif pattern[i] == "*":
            out.append("[^/]*")
            i += 1
        else:
            out.append(re.escape(pattern[i]))
            i += 1
    return re.compile("^" + "".join(out) + "$")


def glob_matches_tracked(pattern: str, tracked: frozenset[str]) -> bool:
    rx = _glob_to_regex(pattern)
    return any(rx.match(path) for path in tracked)


def evaluate(expression: str, tracked: frozenset[str]) -> str:
    """Substitute every `${{ ... }}`, modelling the bug exactly.

    `hashFiles(g)` becomes `H(g)` when `g` matches a tracked file and the EMPTY
    STRING when it does not — which is precisely what GitHub Actions does, and
    precisely how these keys collapsed to constants. Anything else becomes
    `<expr>`, a non-empty placeholder, since `runner.os` and `matrix.name` always
    expand to something.
    """

    def sub(match: re.Match[str]) -> str:
        inner = match.group(1)
        hashed = HASHFILES.match(inner)
        if hashed:
            globs = HASHFILES_ARG.findall(hashed.group(1))
            # `hashFiles` hashes the UNION of its arguments, so it returns '' only
            # when every one of them matches nothing.
            if globs and any(glob_matches_tracked(g, tracked) for g in globs):
                return "H(" + ",".join(globs) + ")"
            return ""
        return f"<{inner}>"

    return EXPRESSION.sub(sub, expression)


def hashfiles_globs(expression: str) -> list[str]:
    globs = []
    for inner in EXPRESSION.findall(expression):
        hashed = HASHFILES.match(inner)
        if hashed:
            globs.extend(HASHFILES_ARG.findall(hashed.group(1)))
    return globs


def workflow_texts() -> dict[str, str]:
    """`{filename: text}` for every tracked workflow.

    Both extensions: GitHub Actions treats `.yaml` and `.yml` identically, so
    matching only one would make a whole workflow invisible to every test here.
    """
    names = sorted(
        p
        for p in tracked_files()
        if p.startswith(WORKFLOW_DIR + "/") and p.endswith((".yml", ".yaml"))
    )
    return {Path(n).name: (ROOT / n).read_text() for n in names}


def _indent(line: str) -> int:
    return len(line) - len(line.lstrip(" "))


def _scalar(lines: list[str], index: int) -> tuple[str, list[str], int]:
    """Read the value at `lines[index]`, inline or as a block/folded scalar.

    Returns `(joined, items, next_index)`. `items` keeps the block's lines separate,
    which is what `restore-keys` and a multi-path `path:` need; `joined` is the
    space-joined form, which is what a folded `>-` condition needs.
    """
    line = lines[index]
    key_indent = _indent(line)
    _, _, inline = line.partition(":")
    inline = inline.strip()
    if inline and inline not in ("|", ">-", ">", "|-"):
        return inline, [inline], index + 1

    items: list[str] = []
    i = index + 1
    while i < len(lines):
        nxt = lines[i]
        if nxt.strip() and _indent(nxt) <= key_indent:
            break
        if nxt.strip():
            items.append(nxt.strip())
        i += 1
    return " ".join(items), items, i


class CacheStep:
    def __init__(self, workflow: str, name: str, paths: list[str], key: str, restore: list[str]):
        self.workflow = workflow
        self.name = name
        self.paths = paths
        self.key = key
        self.restore_keys = restore

    def __repr__(self) -> str:  # pragma: no cover - failure messages only
        return f"CacheStep({self.workflow}, {self.name!r}, key={self.key!r})"


def step_blocks(lines: list[str]) -> list[list[str]]:
    """Every `- ...` list item under a `steps:` key, as a normalised block.

    Blocks rather than a line-by-line state machine, and keyed on the list-item
    dash rather than on `- name:`, because a step is not required to have a name:
    `- uses: actions/cache@v6` is a perfectly ordinary step, and `claude.yml`
    already writes four steps that way. A scanner that only recognised the named
    form skipped such a step *and every field in it* while the inventory
    assertion — which compares only what was found — stayed green.

    This is not a general YAML reader. It requires the list-item dash to be
    indented deeper than its `steps:` key, which is how every workflow here is
    written; the same-indent style YAML also permits would yield no blocks. The
    raw-text cross-check in `test_discovers_the_expected_cache_steps` is what
    turns any such miss into a red rather than a silent pass.
    """
    blocks: list[list[str]] = []
    steps_indent: int | None = None
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()
        if stripped == "steps:":
            steps_indent = _indent(line)
            i += 1
            continue
        if steps_indent is not None and stripped and _indent(line) <= steps_indent:
            steps_indent = None
        if steps_indent is not None and stripped.startswith("- "):
            item_indent = _indent(line)
            # Normalise `  - name: x` to `    name: x` so the whole block sits at
            # one indentation and `_scalar` can read its block scalars.
            block = [line.replace("- ", "  ", 1)]
            j = i + 1
            while j < len(lines):
                nxt = lines[j]
                if nxt.strip() and _indent(nxt) <= item_indent:
                    break
                block.append(nxt)
                j += 1
            blocks.append(block)
            i = j
            continue
        i += 1
    return blocks


# Quote- and whitespace-tolerant, because YAML permits `uses: 'actions/cache@v6'`
# and `uses:  actions/cache@v6`, and a pattern that rejected those would make such
# a step invisible to every assertion here.
CACHE_USES = re.compile(r"^uses:\s*['\"]?(actions/cache@[^'\"\s]+)")

# The raw cross-check counts LINES matching this, not a bare substring. A
# substring count is wrong in both directions: `# ... uses: actions/cache@v3` in a
# comment inflates it into a false red (and ci.yml, codeql.yml and claude.yml all
# discuss this action in prose), while a quoted `uses:` deflates it to zero —
# which, since the parser missed it too, is a SILENT GREEN, exactly the failure
# this cross-check exists to prevent.
CACHE_USES_RAW = re.compile(r"^(?:-\s+)?uses:\s*['\"]?actions/cache@")


def cache_steps() -> list[CacheStep]:
    """Every `actions/cache` step in every tracked workflow, with its values."""
    found: list[CacheStep] = []
    for filename, text in workflow_texts().items():
        for block in step_blocks(text.splitlines()):
            uses = None
            name = None
            for line in block:
                stripped = line.strip()
                match = CACHE_USES.match(stripped)
                if match:
                    uses = match.group(1)
                elif stripped.startswith("name:"):
                    name = stripped.split(":", 1)[1].strip()
            if uses is None:
                continue
            fields: dict[str, object] = {}
            i = 0
            while i < len(block):
                stripped = block[i].strip()
                for field in ("path", "key", "restore-keys"):
                    if stripped.startswith(field + ":"):
                        joined, items, nxt = _scalar(block, i)
                        fields[field] = joined if field == "key" else items
                        i = nxt
                        break
                else:
                    i += 1
            found.append(
                CacheStep(
                    filename,
                    name or uses,
                    list(fields.get("path", [])),  # type: ignore[arg-type]
                    str(fields.get("key", "")),
                    list(fields.get("restore-keys", [])),  # type: ignore[arg-type]
                )
            )
    return found


def ci_lines() -> list[str]:
    return (ROOT / WORKFLOW_DIR / "ci.yml").read_text().splitlines()


def filter_block(text: str) -> dict[str, list[str]]:
    """Parse the FIRST `filters: |` block — YAML inside a YAML string, with comments.

    The first only. No workflow here declares two, but a second one would be
    silently unchecked; `EXPECTED_LITERAL_PATH_COUNTS` catches a file dropping to
    zero, not a file whose second list goes unread.
    """
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if line.strip().startswith("filters:"):
            _, items, _ = _scalar(lines, i)
            break
    else:
        return {}

    filters: dict[str, list[str]] = {}
    current = None
    for item in items:
        if item.startswith("#"):
            continue
        if item.endswith(":"):
            current = item[:-1].strip()
            filters[current] = []
        elif item.startswith("- ") and current is not None:
            filters[current].append(item[2:].strip().strip("'\""))
    return filters


def push_paths(text: str) -> list[str]:
    """The first `paths:` list in the file, in block *or* flow style.

    The FIRST one, not specifically `on.push.paths` — for `claude.yml` that is
    `on.pull_request.paths`. That is deliberate for the only caller, which asks
    whether any path filter names a file that does not exist; every path filter is
    worth that check.

    Flow style (`paths: ['a', 'b']`) is handled because it is already used
    elsewhere in these files — `claude.yml` writes `types: [opened, synchronize]` —
    and a block-only reader returns `[]` for such a file, silently checking
    nothing in it. Still unhandled, and would read as empty: a single scalar
    (`paths: 'a.md'`) and a flow sequence with a trailing comment.
    """
    lines = text.splitlines()
    for i, line in enumerate(lines):
        stripped = line.strip()
        if not stripped.startswith("paths:"):
            continue
        inline = stripped.split(":", 1)[1].strip()
        if inline.startswith("[") and inline.endswith("]"):
            return [p.strip().strip("'\"") for p in inline[1:-1].split(",") if p.strip()]
        if not inline:
            _, items, _ = _scalar(lines, i)
            return [it[2:].strip().strip("'\"") for it in items if it.startswith("- ")]
    return []


def changes_outputs() -> dict[str, str]:
    lines = ci_lines()
    for i, line in enumerate(lines):
        if line.strip() == "outputs:":
            _, items, _ = _scalar(lines, i)
            return {it.split(":")[0].strip(): it.split(":", 1)[1].strip() for it in items}
    return {}


class Step:
    def __init__(self, job: str, name: str, condition: str, comment: str):
        self.job = job
        self.name = name
        self.condition = condition
        self.comment = comment

    @property
    def outputs(self) -> frozenset[str]:
        return frozenset(OUTPUT_REF.findall(self.condition))


def jobs_with_steps() -> dict[str, dict[str, object]]:
    """`{job: {"runs_on": str, "steps": [Step]}}` for ci.yml.

    Only `if:` and `runs-on:` values are read. Nothing scrapes arbitrary lines, so
    the `run: |` block at the `ci` aggregate that mentions `needs.changes.result`
    cannot be mistaken for a condition.
    """
    lines = ci_lines()
    jobs: dict[str, dict[str, object]] = {}
    job = None
    step_name = None
    pending_comment: list[str] = []
    in_steps = False
    for i, line in enumerate(lines):
        stripped = line.strip()
        if not stripped:
            continue
        if _indent(line) == 2 and stripped.endswith(":") and not stripped.startswith("-"):
            job = stripped[:-1]
            jobs[job] = {"runs_on": "", "steps": []}
            in_steps = False
            pending_comment = []
            continue
        if job is None:
            continue
        if stripped.startswith("#"):
            pending_comment.append(stripped)
            continue
        if _indent(line) == 4 and stripped.startswith("runs-on:"):
            joined, _, _ = _scalar(lines, i)
            jobs[job]["runs_on"] = joined  # type: ignore[index]
            pending_comment = []
            continue
        if _indent(line) == 4 and stripped == "steps:":
            in_steps = True
            pending_comment = []
            continue
        name_match = re.match(r"^- name:\s*(.+)$", stripped)
        if in_steps and name_match:
            step_name = name_match.group(1).strip()
            jobs[job]["steps"].append(  # type: ignore[union-attr]
                Step(job, step_name, "", " ".join(pending_comment))
            )
            pending_comment = []
            continue
        if in_steps and stripped.startswith("if:") and jobs[job]["steps"]:  # type: ignore[index]
            joined, _, _ = _scalar(lines, i)
            step = jobs[job]["steps"][-1]  # type: ignore[index]
            step.condition = joined
            # ATTACH any comment sitting between `- name:` and `if:` rather than
            # discarding it: a `# runner-safe:` marker reads just as naturally
            # inside the step as above it, and dropping it would fail the step
            # with "add a marker" when the marker is right there. Resetting
            # afterwards is what stops it leaking onto the NEXT step, which would
            # be worse — a marker excusing a step nobody wrote it for.
            if pending_comment:
                step.comment = (step.comment + " " + " ".join(pending_comment)).strip()
            pending_comment = []
            continue
        pending_comment = []
    return jobs


# The exact post-fix inventory. A floor, not a sample: a scanner that finds the
# steps but not their block-scalar values fails HERE rather than leaving every
# other test iterating an empty set and passing vacuously.
EXPECTED_CACHE_STEPS = {
    ("ci.yml", "Cache Swift packages"): {
        "paths": [".build", "~/Library/Developer/Xcode/DerivedData"],
        "key": "${{ runner.os }}-swift-ci-${{ hashFiles('.github/workflows/ci.yml') }}"
        "-${{ hashFiles('Package.swift') }}",
        "restore_keys": ["${{ runner.os }}-swift-ci-${{ hashFiles('.github/workflows/ci.yml') }}-"],
    },
    ("codeql.yml", "Cache Swift packages"): {
        "paths": [".build", "~/Library/Developer/Xcode/DerivedData"],
        "key": "${{ runner.os }}-swift-codeql-${{ hashFiles('.github/workflows/codeql.yml') }}"
        "-${{ hashFiles('Package.swift') }}",
        "restore_keys": [
            "${{ runner.os }}-swift-codeql-${{ hashFiles('.github/workflows/codeql.yml') }}-"
        ],
    },
    ("documentation.yml", "Cache Swift packages"): {
        "paths": [".build", "~/Library/Developer/Xcode/DerivedData"],
        "key": "${{ runner.os }}-docs-${{ hashFiles('.github/workflows/documentation.yml') }}"
        "-${{ hashFiles('Package.swift') }}",
        "restore_keys": [
            "${{ runner.os }}-docs-${{ hashFiles('.github/workflows/documentation.yml') }}-"
        ],
    },
}

EXPECTED_SWIFT_FILTER = [
    "**/*.swift",
    ".swiftformat",
    ".swiftlint.yml",
    ".swift-version",
    "Package.swift",
    "Scripts/**",
    "Makefile",
    ".github/workflows/ci.yml",
    "Tests/TMDbTests/Resources/**",
    "Sources/TMDb/TMDb.docc/**",
    "README.md",
]

EXPECTED_MARKDOWN_FILTER = [
    "README.md",
    "CLAUDE.md",
    ".github/*.md",
    "**/*.docc/**/*.md",
    ".claude/**/*.md",
    "knowledge/**/*.md",
    ".github/workflows/**",
]

EXPECTED_VERSIONCHECK_FILTER = ["README.md", "CHANGELOG.md"]

EXPECTED_DOCS_FILTER = ["**/*.docc/**"]

# Per-workflow, not a global total. A single `assertGreaterEqual(checked, 10)`
# would be satisfied by ci.yml's 11 alone, so the other five files could all
# parse to zero — the exact slack `run-script-tests.py` argues against. These are
# also the only assertion covering claude.yml, integration.yml and
# documentation.yml, which have no `EXPECTED_*_FILTER` pin.
EXPECTED_LITERAL_PATH_COUNTS = {
    "ci.yml": 11,
    "claude.yml": 0,
    "codeql.yml": 0,
    "documentation.yml": 1,
    "integration-failure.yml": 0,
    "integration.yml": 2,
}

EXPECTED_LINT_GATE_OUTPUTS = frozenset({"swift", "markdown", "versioncheck"})


class CacheKeyTests(unittest.TestCase):
    def setUp(self):
        self.tracked = tracked_files()
        self.steps = cache_steps()

    def test_discovers_the_expected_cache_steps(self):
        # Cross-check the parse against raw text before trusting it. `uses:
        # actions/cache@` is a literal the scanner cannot rewrite away, so if the
        # structured walk misses a step — because it was written in a shape the
        # walk does not recognise — the two counts diverge and this fails, rather
        # than every other test in the class quietly iterating a short list.
        raw = sum(
            1
            for text in workflow_texts().values()
            for line in text.splitlines()
            if CACHE_USES_RAW.match(line.strip())
        )
        self.assertEqual(
            len(self.steps),
            raw,
            "a cache step is declared in a form the scanner cannot read — every "
            "assertion below would skip it silently",
        )

        found = {(s.workflow, s.name): s for s in self.steps}
        self.assertEqual(
            sorted(found),
            sorted(EXPECTED_CACHE_STEPS),
            "cache-step inventory drifted — add the new step here in the same commit",
        )
        for coord, expected in EXPECTED_CACHE_STEPS.items():
            step = found[coord]
            with self.subTest(step=coord):
                self.assertEqual(step.paths, expected["paths"])
                self.assertEqual(step.key, expected["key"])
                self.assertEqual(step.restore_keys, expected["restore_keys"])

        globs = sorted(g for s in self.steps for g in hashfiles_globs(s.key))
        self.assertEqual(
            globs,
            [
                ".github/workflows/ci.yml",
                ".github/workflows/codeql.yml",
                ".github/workflows/documentation.yml",
                "Package.swift",
                "Package.swift",
                "Package.swift",
            ],
        )

    def test_every_hashfiles_glob_matches_a_tracked_file(self):
        checked = 0
        for step in self.steps:
            for expression in [step.key, *step.restore_keys]:
                for glob in hashfiles_globs(expression):
                    checked += 1
                    with self.subTest(step=step.name, workflow=step.workflow, glob=glob):
                        self.assertTrue(
                            glob_matches_tracked(glob, self.tracked),
                            f"hashFiles('{glob}') matches no tracked file, so it returns "
                            "the empty string and the key degrades to a constant",
                        )
        self.assertGreaterEqual(checked, 8, "floor: found no hashFiles globs to check")

    def test_no_cache_key_collapses_when_hashfiles_returns_empty(self):
        self.assertTrue(self.steps, "floor: no cache steps discovered")
        for step in self.steps:
            with self.subTest(step=step.name, workflow=step.workflow):
                self.assertIn(
                    "H(",
                    evaluate(step.key, self.tracked),
                    "every hash in this key degrades to '' — the key is a constant",
                )

    def test_every_restore_key_retains_a_hash_and_stays_in_its_own_namespace(self):
        checked = 0
        for step in self.steps:
            key = evaluate(step.key, self.tracked)
            for restore in step.restore_keys:
                checked += 1
                resolved = evaluate(restore, self.tracked)
                with self.subTest(step=step.name, workflow=step.workflow, restore=restore):
                    self.assertIn(
                        "H(",
                        resolved,
                        "a bare restore prefix re-imports the pre-bump cache on the very "
                        "miss the key exists to cause",
                    )
                    self.assertTrue(
                        key.startswith(resolved) and key != resolved,
                        f"{resolved!r} is not a strict prefix of its own key {key!r}",
                    )
        self.assertGreaterEqual(checked, 3, "floor: found no restore-keys to check")

    def test_cache_steps_sharing_a_path_do_not_share_a_namespace(self):
        compared = 0
        for i, a in enumerate(self.steps):
            for b in self.steps[i + 1 :]:
                if not set(a.paths) & set(b.paths):
                    continue
                compared += 1
                a_key, b_key = evaluate(a.key, self.tracked), evaluate(b.key, self.tracked)
                with self.subTest(a=(a.workflow, a.name), b=(b.workflow, b.name)):
                    self.assertNotEqual(a_key, b_key, "two cache steps write the same key")
                    for restore in a.restore_keys:
                        self.assertFalse(
                            b_key.startswith(evaluate(restore, self.tracked)),
                            f"{a.workflow} would restore {b.workflow}'s cache",
                        )
                    for restore in b.restore_keys:
                        self.assertFalse(
                            a_key.startswith(evaluate(restore, self.tracked)),
                            f"{b.workflow} would restore {a.workflow}'s cache",
                        )
        self.assertGreaterEqual(compared, 1, "floor: no path-sharing pairs compared")

    def test_each_cache_key_hashes_the_workflow_file_it_is_declared_in(self):
        self.assertTrue(self.steps, "floor: no cache steps discovered")
        for step in self.steps:
            own = f"{WORKFLOW_DIR}/{step.workflow}"
            with self.subTest(step=step.name, workflow=step.workflow):
                self.assertIn(
                    own,
                    hashfiles_globs(step.key),
                    f"{step.workflow}'s key does not hash {own}, so this workflow's own "
                    "DEVELOPER_DIR pin cannot invalidate its cache",
                )

    def test_no_config_lists_an_untracked_literal_path(self):
        per_file: dict[str, int] = {}
        for filename, text in workflow_texts().items():
            candidates = list(push_paths(text))
            for patterns in filter_block(text).values():
                candidates.extend(patterns)
            literals = [p for p in candidates if "*" not in p]
            per_file[filename] = len(literals)
            for pattern in literals:
                with self.subTest(workflow=filename, pattern=pattern):
                    self.assertIn(
                        pattern,
                        self.tracked,
                        f"{filename} lists '{pattern}', which is not tracked, so the "
                        "entry can never fire",
                    )
        self.assertEqual(
            per_file,
            EXPECTED_LITERAL_PATH_COUNTS,
            "a workflow's paths/filters stopped parsing (or gained entries) — a file "
            "that silently yields 0 is checked by nothing. A NEW workflow must be "
            "added to EXPECTED_LITERAL_PATH_COUNTS in the same commit. (Counts are "
            "occurrences, not distinct paths: ci.yml lists README.md three times.)",
        )


class ChangeGateTests(unittest.TestCase):
    def setUp(self):
        self.ci = (ROOT / WORKFLOW_DIR / "ci.yml").read_text()
        self.filters = filter_block(self.ci)
        self.jobs = jobs_with_steps()

    def test_extracts_the_expected_gate_inventory(self):
        lint = self.jobs["lint"]
        referenced = frozenset(
            output for step in lint["steps"] for output in step.outputs  # type: ignore[union-attr]
        )
        self.assertEqual(
            referenced,
            EXPECTED_LINT_GATE_OUTPUTS,
            "the scanner did not read the Lint job's conditions as expected — a folded "
            "`if: >-` it silently skipped would make the subset test below vacuous",
        )
        self.assertGreaterEqual(len(lint["steps"]), 9)  # type: ignore[arg-type]

    def test_every_filter_key_is_exported_as_an_output(self):
        outputs = changes_outputs()
        self.assertTrue(self.filters, "floor: no filters parsed")
        for key in self.filters:
            with self.subTest(filter=key):
                self.assertIn(
                    key,
                    outputs,
                    f"'{key}' is filtered but never exported, so every "
                    f"needs.changes.outputs.{key} is the empty string and its steps "
                    "silently never run",
                )

    def test_every_output_is_forced_on_for_the_weekly_run(self):
        """A new output without the override would silently skip its jobs weekly."""
        self.assertIn("\n  schedule:\n", self.ci, "floor: ci.yml has no weekly run")
        for key, value in changes_outputs().items():
            with self.subTest(output=key):
                self.assertEqual(
                    value,
                    f"${{{{ github.event_name == 'schedule' || steps.filter.outputs.{key} }}}}",
                )

    def test_every_referenced_output_exists(self):
        outputs = set(changes_outputs())
        referenced = set(OUTPUT_REF.findall(self.ci))
        self.assertTrue(referenced, "floor: no output references found")
        self.assertEqual(
            referenced - outputs,
            set(),
            "a gate references an output the changes job does not export",
        )

    def test_checkout_condition_covers_every_step_condition(self):
        checked = 0
        for name, job in self.jobs.items():
            steps = job["steps"]  # type: ignore[index]
            checkout = next((s for s in steps if s.name == "Checkout"), None)
            if checkout is None or not checkout.condition:
                continue
            checked += 1
            for step in steps:
                with self.subTest(job=name, step=step.name):
                    self.assertTrue(
                        step.outputs <= checkout.outputs,
                        f"{name}/{step.name} is gated on "
                        f"{sorted(step.outputs - checkout.outputs)}, which Checkout is "
                        "not — it would run with no repository on disk",
                    )
        self.assertGreaterEqual(checked, 1, "floor: no gated Checkout found")

    def test_runner_selection_covers_every_step_condition(self):
        checked = 0
        for name, job in self.jobs.items():
            runner_outputs = frozenset(OUTPUT_REF.findall(str(job["runs_on"])))
            if not runner_outputs:
                continue
            checked += 1
            for step in job["steps"]:  # type: ignore[union-attr]
                uncovered = step.outputs - runner_outputs
                if not uncovered:
                    continue
                with self.subTest(job=name, step=step.name):
                    self.assertIn(
                        "# runner-safe:",
                        step.comment,
                        f"{name}/{step.name} can run on a runner selected by "
                        f"{sorted(runner_outputs)} while gated on {sorted(uncovered)}; "
                        "add a '# runner-safe:' comment saying why that is acceptable",
                    )
        self.assertGreaterEqual(checked, 1, "floor: no expression-selected runners found")

    def test_swift_filter_matches_its_exact_declared_inventory(self):
        self.assertEqual(
            self.filters.get("swift"),
            EXPECTED_SWIFT_FILTER,
            "the `swift` filter gates five jobs whose skipped steps still report "
            "success — any change here must be deliberate and diff-visible",
        )

    def test_markdown_filter_matches_its_exact_declared_inventory(self):
        self.assertEqual(self.filters.get("markdown"), EXPECTED_MARKDOWN_FILTER)

    def test_docs_filter_covers_every_docc_catalog(self):
        self.assertEqual(self.filters.get("docs"), EXPECTED_DOCS_FILTER)

    def test_the_docs_build_is_the_same_command_in_both_workflows(self):
        # Pull requests check the docs in ci.yml; documentation.yml builds the site
        # it deploys from `main`. If the flags drift apart, a PR can pass a docs
        # build that then fails, or publishes something different, after merging.
        commands = {}
        for filename in ("ci.yml", "documentation.yml"):
            for block in step_blocks(workflow_texts()[filename].splitlines()):
                if block[0].strip() != "name: Build documentation":
                    continue
                for i, line in enumerate(block):
                    if line.strip().startswith("run:"):
                        commands[filename] = _scalar(block, i)[1]
        self.assertEqual(sorted(commands), ["ci.yml", "documentation.yml"])
        self.assertIn("--warnings-as-errors", commands["ci.yml"], "floor: command not read")
        self.assertEqual(commands["ci.yml"], commands["documentation.yml"])

    def test_versioncheck_filter_lists_its_consumer_inputs(self):
        self.assertEqual(self.filters.get("versioncheck"), EXPECTED_VERSIONCHECK_FILTER)

        # Assert the consumer is named in the COMMENT ABOVE the block, not merely
        # somewhere in the file: `check-readme-version.py` also appears in the
        # step's own `run:` line, so a whole-file `assertIn` would be satisfied by
        # that alone and deleting the explanation would not go red. This filter
        # exists only for that script, and a reader who cannot see why will widen
        # it back into `swift`.
        lines = self.ci.splitlines()
        index = next(i for i, line in enumerate(lines) if line.strip() == "versioncheck:")
        preamble = " ".join(
            line.strip() for line in lines[max(0, index - 8) : index] if line.strip().startswith("#")
        )
        self.assertIn(
            "check-readme-version.py",
            preamble,
            "name the consumer in the comment beside the filter that exists for it",
        )


class StepScannerTests(unittest.TestCase):
    """Exercise the scanner against CONSTRUCTED YAML, not just the six real files.

    Everything above reads the tracked workflows, so the scanner is only ever
    tested on shapes this repo happens to write today. That is how a real blind
    spot survived a full review round: a cache step in the bare `- uses:` form was
    invisible, and no assertion could see it because no workflow used that form.
    `test_build_run_list.py` already sets this precedent — it feeds its parser
    synthetic inputs and asserts on the output directly.
    """

    def blocks(self, text: str) -> list[list[str]]:
        return step_blocks(text.splitlines())

    def test_reads_a_named_step(self):
        text = "jobs:\n  a:\n    steps:\n      - name: One\n        uses: actions/checkout@v7\n"
        self.assertEqual(len(self.blocks(text)), 1)

    def test_reads_a_nameless_step(self):
        text = "jobs:\n  a:\n    steps:\n      - uses: actions/cache@v6\n        with:\n          key: k\n"
        self.assertEqual(len(self.blocks(text)), 1)

    def test_a_dash_inside_a_run_block_is_not_a_step(self):
        text = (
            "jobs:\n  a:\n    steps:\n      - name: One\n        run: |\n"
            "          echo hi\n          - not a step\n          - nor this\n"
        )
        self.assertEqual(len(self.blocks(text)), 1)

    def test_a_job_without_steps_yields_nothing(self):
        text = "jobs:\n  a:\n    uses: ./.github/workflows/other.yml\n"
        self.assertEqual(self.blocks(text), [])

    def test_a_second_job_does_not_leak_into_the_first(self):
        text = (
            "jobs:\n  a:\n    steps:\n      - name: One\n        uses: actions/checkout@v7\n"
            "  b:\n    runs-on: ubuntu-latest\n    steps:\n      - name: Two\n        run: echo\n"
        )
        self.assertEqual(len(self.blocks(text)), 2)

    def test_the_raw_cross_check_matches_every_uses_spelling(self):
        for spelling in (
            "- uses: actions/cache@v6",
            "uses: actions/cache@v6",
            "uses:  actions/cache@v6",
            "uses: 'actions/cache@v6'",
            'uses: "actions/cache@v6"',
        ):
            with self.subTest(spelling=spelling):
                self.assertTrue(
                    CACHE_USES_RAW.match(spelling),
                    "a cache step written this way would evade the cross-check AND "
                    "the parser — a silent green",
                )

    def test_the_raw_cross_check_ignores_prose(self):
        # These workflows discuss `actions/cache` in comments; counting substrings
        # would turn that prose into a false red naming a step that does not exist.
        for prose in (
            "# Historically this was uses: actions/cache@v3",
            "# see uses: actions/cache@v6 above",
        ):
            with self.subTest(prose=prose):
                self.assertIsNone(CACHE_USES_RAW.match(prose))

    def test_the_step_regex_accepts_a_quoted_uses(self):
        self.assertEqual(
            CACHE_USES.match("uses: 'actions/cache@v6'").group(1), "actions/cache@v6"
        )

    def test_push_paths_reads_block_and_flow_style(self):
        block = "on:\n  push:\n    paths:\n      - 'a.md'\n      - 'b.md'\n"
        flow = "on:\n  push:\n    paths: ['a.md', 'b.md']\n"
        self.assertEqual(push_paths(block), ["a.md", "b.md"])
        self.assertEqual(push_paths(flow), ["a.md", "b.md"])

    def test_push_paths_does_not_match_paths_ignore(self):
        self.assertEqual(push_paths("on:\n  push:\n    paths-ignore:\n      - 'a.md'\n"), [])

    def test_evaluate_collapses_only_when_every_glob_misses(self):
        tracked = frozenset({"Package.swift"})
        self.assertEqual(evaluate("${{ hashFiles('nope') }}", tracked), "")
        self.assertIn("H(", evaluate("${{ hashFiles('nope', 'Package.swift') }}", tracked))


TOOLCHAIN_COMMAND = re.compile(r"\b(?:swift\s+(?:build|test)|xcodebuild)\b")

# The exact job-level timeouts, in minutes (issue #435). Each is roughly 3x the
# p95 of that job's successful runs over the 40 most recent green CI runs
# (2026-12-03): build-test ~11 min, build-test-linux ~5 min, the two timezone
# jobs ~4 min. build-platforms (four platform builds plus the docs) is sized from
# the ~8 min those took as separate jobs. Without one, a test parked on a
# never-resumed continuation holds the job for GitHub's 6-hour default — and
# `.timeLimit` cannot rescue that case (see knowledge/gotchas.md).
EXPECTED_JOB_TIMEOUTS = {
    "build-test": 35,
    "build-platforms": 30,
    "build-test-linux": 15,
    "unit-test-timezones": 15,
}


def job_bodies() -> dict[str, list[str]]:
    """`{job: [non-comment lines]}` for ci.yml, split at the 2-space job keys."""
    bodies: dict[str, list[str]] = {}
    job = None
    in_jobs = False
    for line in ci_lines():
        stripped = line.strip()
        if _indent(line) == 0 and stripped:
            in_jobs = stripped == "jobs:"
            job = None
            continue
        if not in_jobs or not stripped:
            continue
        if _indent(line) == 2 and stripped.endswith(":") and not stripped.startswith("#"):
            job = stripped[:-1]
            bodies[job] = []
            continue
        if job is not None and not stripped.startswith("#"):
            bodies[job].append(line)
    return bodies


def job_timeouts() -> dict[str, int]:
    """`{job: minutes}` for every ci.yml job declaring a job-level `timeout-minutes`."""
    timeouts: dict[str, int] = {}
    for job, lines in job_bodies().items():
        for line in lines:
            match = re.match(r"^timeout-minutes:\s*(\d+)\s*$", line.strip())
            if _indent(line) == 4 and match:
                timeouts[job] = int(match.group(1))
    return timeouts


class JobTimeoutTests(unittest.TestCase):
    """A hung test must fail the job in minutes, not burn the 6-hour default (#435)."""

    def setUp(self):
        self.bodies = job_bodies()
        self.timeouts = job_timeouts()

    def test_job_scanner_finds_every_ci_job(self):
        # Floor: a scanner that stops at the first job would make the tests below
        # vacuous.
        self.assertGreaterEqual(len(self.bodies), 8)
        self.assertIn("ci", self.bodies)

    def test_job_timeouts_match_their_declared_inventory(self):
        self.assertEqual(self.timeouts, EXPECTED_JOB_TIMEOUTS)

    def test_every_job_running_the_toolchain_has_a_timeout(self):
        toolchain_jobs = {
            job
            for job, lines in self.bodies.items()
            if any(TOOLCHAIN_COMMAND.search(line) for line in lines)
        }
        self.assertEqual(
            toolchain_jobs,
            set(EXPECTED_JOB_TIMEOUTS),
            "floor: the jobs that run `swift build`/`swift test`/`xcodebuild` changed — "
            "give any new one a `timeout-minutes` and add it to EXPECTED_JOB_TIMEOUTS",
        )
        for job in toolchain_jobs:
            with self.subTest(job=job):
                self.assertIn(job, self.timeouts, f"{job} runs the toolchain with no timeout-minutes")

    def test_no_timeout_is_as_long_as_the_six_hour_default(self):
        for job, minutes in self.timeouts.items():
            with self.subTest(job=job):
                self.assertGreater(minutes, 0)
                self.assertLessEqual(minutes, 60)


AGGREGATE_JOB = "ci"

# Everything the aggregate may accept. `skipped` is a job turned off on purpose by a
# job-level `if:`. One skipped because its dependency broke is still caught, since
# every job is in `needs:` and the dependency's own result is not on this list.
AGGREGATE_PASSING_RESULTS = ("success", "skipped")

# `abandoned` is undocumented but real: it is what `needs.<job>.result` held in run
# 51030180030 for two jobs no runner ever picked up, while the API showed those jobs
# as `cancelled`. The aggregate passed. The last two stand in for whatever else
# GitHub adds.
AGGREGATE_FAILING_RESULTS = ("failure", "cancelled", "abandoned", "timed_out", "something_new")


def aggregate_needs() -> list[str]:
    for line in job_bodies()[AGGREGATE_JOB]:
        match = re.match(r"^needs:\s*\[(.*)\]$", line.strip())
        if match:
            return [job.strip() for job in match.group(1).split(",") if job.strip()]
    return []


def aggregate_step() -> dict[str, str]:
    """`{"RESULTS": expression, "run": script}` for the aggregate's only step."""
    lines = job_bodies()[AGGREGATE_JOB]
    step: dict[str, str] = {}
    for i, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("RESULTS:"):
            step["RESULTS"] = stripped.partition(":")[2].strip()
        elif stripped.startswith("run:"):
            _, items, _ = _scalar(lines, i)
            step["run"] = "\n".join(items)
    return step


class AggregateResultTests(unittest.TestCase):
    """The `CI` job passes only on results known to be fine.

    These run the script out of ci.yml rather than matching its text, so what is
    pinned is the verdict and not the spelling.
    """

    def setUp(self):
        self.step = aggregate_step()

    def verdict(self, *results: str) -> int:
        # `bash -e` is the shell GitHub gives a `run:` step with no `shell:`.
        return subprocess.run(
            ["bash", "-e", "-c", self.step["run"]],
            env={**os.environ, "RESULTS": " ".join(results)},
            capture_output=True,
            text=True,
        ).returncode

    def test_aggregate_needs_every_other_job(self):
        self.assertEqual(
            sorted(aggregate_needs()),
            sorted(set(job_bodies()) - {AGGREGATE_JOB}),
            "a job missing from the aggregate's `needs:` can fail while `CI` stays green",
        )

    def test_aggregate_reads_the_result_of_every_needed_job(self):
        self.assertEqual(self.step["RESULTS"], "${{ join(needs.*.result, ' ') }}")

    def test_passes_when_every_job_succeeded_or_was_skipped(self):
        self.assertEqual(self.verdict(*["success"] * 7), 0)
        for result in AGGREGATE_PASSING_RESULTS:
            with self.subTest(result=result):
                self.assertEqual(self.verdict("success", result, "success"), 0)

    def test_fails_on_any_other_result_in_any_position(self):
        for result in AGGREGATE_FAILING_RESULTS:
            for position in range(3):
                results = ["success", "skipped", "success"]
                results[position] = result
                with self.subTest(results=results):
                    self.assertEqual(self.verdict(*results), 1)

    def test_fails_when_there_are_no_results_to_check(self):
        self.assertEqual(self.verdict(), 1)


if __name__ == "__main__":
    unittest.main()
