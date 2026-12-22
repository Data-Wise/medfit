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


def envelope(errors=(), warnings=()):
    return {"check": {"errors": list(errors), "warnings": list(warnings)}}


class Network(unittest.TestCase):
    def test_defaults_turn_incoming_off_and_bound_the_timeout(self):
        env = check_dev.check_env({"PATH": "x"})
        self.assertEqual(env["_R_CHECK_CRAN_INCOMING_"], "false")
        self.assertEqual(env["_R_CHECK_CRAN_INCOMING_REMOTE_"], "false")
        self.assertEqual(env["R_DEFAULT_INTERNET_TIMEOUT"], "120")
        self.assertEqual(env["PATH"], "x")

    def test_explicit_environment_wins(self):
        env = check_dev.check_env({"R_DEFAULT_INTERNET_TIMEOUT": "600", "_R_CHECK_CRAN_INCOMING_": "true"})
        self.assertEqual(env["R_DEFAULT_INTERNET_TIMEOUT"], "600")
        self.assertEqual(env["_R_CHECK_CRAN_INCOMING_"], "true")

    def test_network_only_failures_are_retried(self):
        self.assertTrue(check_dev.network_only(envelope(
            warnings=["unable to access index for repository https://cloud.r-project.org/src/contrib"])))
        self.assertTrue(check_dev.network_only(envelope(
            errors=["cannot open URL 'https://cran.r-project.org/src/contrib/PACKAGES.in'"],
            warnings=["Timeout of 60 seconds was reached"])))

    def test_mixed_or_empty_failures_are_not_retried(self):
        self.assertFalse(check_dev.network_only(envelope()))
        self.assertFalse(check_dev.network_only(None))
        self.assertFalse(check_dev.network_only(envelope(
            warnings=["unable to access index for repository x", "Undocumented arguments in 'fit_sem'"])))
        self.assertFalse(check_dev.network_only(envelope(errors=["Running the tests in 'tests/testthat.R' failed"])))


class Judge(unittest.TestCase):
    def test_a_clean_envelope_passes(self):
        log = Path(__file__)
        chk = {"status": "ok", "incomplete": False, "output_format": "json",
               "check": {"exit_status": [0], "errors": [], "warnings": [], "notes": [], "log_paths": [str(log)]}}
        self.assertEqual(check_dev.judge_check(type("P", (), {"returncode": 0})(), chk), [])

    def test_a_warning_or_missing_envelope_fails(self):
        p = type("P", (), {"returncode": 0})()
        self.assertEqual(check_dev.judge_check(p, None), ["check emitted no envelope"])
        chk = {"status": "warn", "incomplete": False, "output_format": "json",
               "check": {"exit_status": [0], "errors": [], "warnings": ["w"], "notes": [],
                         "log_paths": [str(Path(__file__))]}}
        self.assertEqual(check_dev.judge_check(p, chk), ["check warnings: 1"])


if __name__ == "__main__":
    unittest.main()
