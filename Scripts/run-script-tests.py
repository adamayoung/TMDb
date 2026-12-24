#!/usr/bin/env python3
"""Run the `Scripts/tests` suites, and fail unless it ran exactly the expected count.

`python3 -m unittest discover` **exits 0 when it collects nothing**. Python 3.9's
`unittest/main.py` ends with `sys.exit(not self.result.wasSuccessful())`, and
`wasSuccessful()` is True when `testsRun == 0`; the `_NO_TESTS_EXITCODE = 5`
that would have caught it did not arrive until 3.12, and the `python3` on this
repo's PATH is Xcode's 3.9.6.

So a bare `discover` would let a renamed test file, a renamed directory, a wrong
working directory, or a file that stops matching the `test*.py` pattern turn the
gate into a no-op whose green is **byte-identical** to a passing suite.
`Scripts/check-fixtures.py` states the rule outright: a checker whose green is
indistinguishable from "it never ran" is not a checker.

The count is exact, not a floor. A floor drifts below reality every time a test
is added without raising it, and a floor that has drifted lets a whole suite be
deleted while the count still clears it. An exact count fails in both
directions, so the constant is bumped in the same commit that adds or retires a
test.
"""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / "Scripts" / "tests"

# The exact number of tests under Scripts/tests: 38 in test_workflow_gates.py.
EXPECTED_TESTS = 38


def main() -> None:
    if not TESTS.is_dir():
        print(f"run-script-tests: {TESTS} does not exist.", file=sys.stderr)
        sys.exit(1)

    suite = unittest.defaultTestLoader.discover(str(TESTS), top_level_dir=str(TESTS))

    # `discover` reports an import failure as a synthetic _FailedTest rather than
    # raising, so it would otherwise be counted as a collected test and run to a
    # normal red. That is fine — but it must not be mistaken for coverage.
    count = suite.countTestCases()
    if count != EXPECTED_TESTS:
        print(
            f"run-script-tests: collected {count} tests under {TESTS.relative_to(ROOT)}, "
            f"expected exactly {EXPECTED_TESTS}.\n"
            "  Fewer: a renamed file, a renamed directory, or a filename no longer matching\n"
            "  the `test*.py` discovery pattern silently empties this gate, and an empty run\n"
            "  exits 0 on Python 3.9, so it would look identical to a pass.\n"
            "  More: a test was added. Set EXPECTED_TESTS in Scripts/run-script-tests.py to\n"
            f"  {count} in the same commit.",
            file=sys.stderr,
        )
        sys.exit(1)

    print(f"run-script-tests: {count} tests collected under {TESTS.relative_to(ROOT)}.")
    result = unittest.TextTestRunner(verbosity=1).run(suite)

    if not result.wasSuccessful():
        sys.exit(1)

    # Re-assert the count against what actually EXECUTED. `wasSuccessful()`
    # counts a skip as a success, so a `@unittest.skip` on a class, or a
    # `raise unittest.SkipTest` in `setUpModule`, would keep both the
    # collection count and the exit status green while running no assertions
    # at all.
    executed = result.testsRun - len(result.skipped) - len(result.expectedFailures)
    if executed != EXPECTED_TESTS:
        print(
            f"run-script-tests: only {executed} of {count} tests actually ran "
            f"({len(result.skipped)} skipped), expected {EXPECTED_TESTS}.\n"
            "  A skipped suite passes without asserting anything. Remove the skip, or\n"
            "  lower EXPECTED_TESTS deliberately if the tests were genuinely retired.",
            file=sys.stderr,
        )
        sys.exit(1)


if __name__ == "__main__":
    main()
