"""Test the worker result protocol and partitioning."""

import importlib.util
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "workers", Path(__file__).with_name("check-local-workers.py")
)
workers = importlib.util.module_from_spec(spec)
spec.loader.exec_module(workers)

TOTALS = (
    "test_totals files=1 blocks=1 passed=1 failed=0 errors=0 warnings=0 skipped=0\n"
)
FINISH = 'test_file finish file="test-one.R" seconds=0.5\n'


class Workers(unittest.TestCase):
    def test_complete(self):
        self.assertEqual(workers.inspect(FINISH + TOTALS, ["test-one.R"], 0)[0], 0)

    def test_missing_duplicate_or_wrong_result(self):
        for evidence in (TOTALS, FINISH * 2 + TOTALS, FINISH + TOTALS * 2, FINISH):
            with self.subTest(evidence=evidence), self.assertRaises(ValueError):
                workers.inspect(evidence, ["test-one.R"], 0)
        with self.assertRaises(ValueError):
            workers.inspect(FINISH + TOTALS, ["test-other.R"], 0)

    def test_reported_failure_is_fatal(self):
        self.assertEqual(
            workers.inspect(TOTALS.replace("failed=0", "failed=1"), ["test-one.R"], 1)[
                0
            ],
            1,
        )

    def test_partitions(self):
        # Git supplies every tracked test even if the checkout is sparse.
        names = [
            f"tests/testthat/{name}"
            for name in (
                "test-a.R",
                "test-b.R",
                "test-c.R",
                "test-d.R",
                "helper.R",
            )
        ]
        with patch.object(
            workers,
            "git",
            side_effect=["\0".join(names) + "\0", "test-a.R\ntest-c.R\n"],
        ) as git:
            self.assertEqual(
                workers.partitions(Path("/sparse/checkout"), "reviewed"),
                (["test-a.R", "test-b.R"], ["test-c.R", "test-d.R"]),
            )
            self.assertEqual(git.call_args_list[0].args[5], "reviewed")

    def test_unsupported_file(self):
        with (
            patch.object(
                workers,
                "git",
                return_value="tests/testthat/test-a.R\0tests/testthat/test_bad.R\0",
            ),
            self.assertRaisesRegex(ValueError, "unsupported test file layout"),
        ):
            workers.partitions(Path("/sparse/checkout"), "reviewed")


if __name__ == "__main__":
    unittest.main()
