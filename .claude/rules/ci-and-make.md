---
paths:
  - ".github/workflows/*.yml"
  - "Makefile"
  - "Scripts/**/*.py"
---

# CI and `make` are two implementations, and neither calls the other

**No workflow runs `make`.** A check added to a `make` target gates only a
local `make ci`; CI stays green without it. Wire a new check in both places,
and add its inputs to the `changes` paths filter in `ci.yml`, or a PR touching
only those inputs skips the job that runs it.

**In the `Lint` job, `Checkout` is conditional too.** Its condition must be
the union of every step's condition, or a step runs with no repository on
disk. `Scripts/tests/test_workflow_gates.py` asserts it.

**A filter key with no line under the `changes` job's `outputs:` is an empty
string**, so the step it gates never runs while the job reports success.
Prefer an existing key.

**A new job gates nothing until `main`'s ruleset names it.** The ruleset lists
required checks by job name, and only the maintainer can edit it. Renaming a
required job leaves every PR waiting on a check that never reports. The live
list:

```bash
gh api repos/adamayoung/TMDb/rules/branches/main \
  --jq '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context'
```

**Test `needs.<job>.result` against the good values** (`success`, `skipped`),
never the bad ones. A job no runner picked up has the result `abandoned`.

**`hashFiles` over a pattern that matches nothing returns `''`**, so a cache
key built from it is a constant.

**Merging to `main` runs neither CI nor Integration.** A change to a workflow
is proven by the PR's own run, or by dispatching the workflow on the branch.

**`Scripts/run-script-tests.py` asserts an exact test count.** Adding or
removing a test under `Scripts/tests/` means changing `EXPECTED_TESTS` in the
same commit.

Details: `knowledge/gotchas.md`, under **Tooling**.
