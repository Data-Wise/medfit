"""Test the closing lines of scripts/check-dev.py."""

import contextlib
import importlib.util
import io
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("check_dev", Path(__file__).with_name("check-dev.py"))
check_dev = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check_dev)


def finish(failures):
    check_dev.failures[:] = failures
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = check_dev.finish(Path("evidence"))
    check_dev.failures.clear()
    return code, out.getvalue()


class Finish(unittest.TestCase):
    def test_pass_names_both_tiers(self):
        # The full suite is tier 2 only (scripts/README.md#local-verification): a PASS must not tell every PR to run it.
        code, text = finish([])
        self.assertEqual(code, 0)
        self.assertIn("check-dev: PASS", text)
        self.assertNotIn("Run the full source suite separately", text)
        lines = [x for x in text.splitlines() if "devtools::test()" in x or "--full-tests" in x]
        self.assertTrue(any("tier 1" in x.lower() and "devtools::test()" in x for x in lines), text)
        full = [x for x in lines if "--full-tests" in x]
        self.assertEqual(len(full), 1, text)
        self.assertIn("tier 2", full[0].lower())

    def test_fail_has_no_next_step(self):
        code, text = finish(["lint"])
        self.assertEqual(code, 1)
        self.assertIn("1 failure(s)", text)
        self.assertNotIn("--full-tests", text)
        self.assertNotIn("devtools::test()", text)


if __name__ == "__main__":
    unittest.main()
