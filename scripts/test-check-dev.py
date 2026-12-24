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


class SiteIndex(unittest.TestCase):
    def drive(self, code):
        calls = []
        def fake(cmd, cwd, env=None, log=None):
            calls.append((cmd, cwd, env))
            return type("P", (), {"returncode": code})()
        saved = check_dev.run
        check_dev.run = fake
        check_dev.failures.clear()
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                check_dev.check_site_index(Path("evidence"), {"R_LIBS": "lib"})
            return calls, list(check_dev.failures)
        finally:
            check_dev.run = saved
            check_dev.failures.clear()

    def test_an_incomplete_index_fails_the_check(self):
        calls, failed = self.drive(1)
        self.assertEqual(calls, [(["Rscript", "-e", "pkgdown::check_pkgdown()"], check_dev.REPO, {"R_LIBS": "lib"})])
        self.assertEqual(len(failed), 1)
        self.assertIn("check_pkgdown", failed[0])

    def test_a_complete_index_passes(self):
        self.assertEqual(self.drive(0)[1], [])

    def test_it_runs_without_the_site_option(self):
        import inspect
        body = inspect.getsource(check_dev.main)
        self.assertRegex(body, r"(?m)^    check_site_index\(out, env\)$")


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

    def test_local_failures_that_look_like_network_are_not_retried(self):
        # Planted false positives: each is a real failure that the first, broader regex matched.
        for text in ["Packages required but not available: 'lavaan'",
                     "Packages unavailable to check Rd xrefs: 'OpenMx'",
                     "Running 'test-bootstrap-timeout.R' failed",
                     "cannot open the connection to 'tests/testthat/_snaps/x.md'"]:
            self.assertFalse(check_dev.network_only(envelope(warnings=[text])), text)

    def test_mixed_or_empty_failures_are_not_retried(self):
        self.assertFalse(check_dev.network_only(envelope()))
        self.assertFalse(check_dev.network_only(None))
        self.assertFalse(check_dev.network_only(envelope(
            warnings=["unable to access index for repository x", "Undocumented arguments in 'fit_sem'"])))
        self.assertFalse(check_dev.network_only(envelope(errors=["Running the tests in 'tests/testthat.R' failed"])))


def clean(log):
    return {"status": "ok", "incomplete": False, "output_format": "json",
            "check": {"exit_status": [0], "errors": [], "warnings": [], "notes": [], "log_paths": [str(log)]}}


class Retry(unittest.TestCase):
    def drive(self, results):
        import tempfile
        calls = []
        out = Path(tempfile.mkdtemp())
        def fake(module, args, o, name, env):
            calls.append(env)
            (o / "check.log").write_text(f"run {len(calls)}")
            (o / "check.json").write_text(f"{len(calls)}")
            return type("P", (), {"returncode": 0})(), results[len(calls) - 1]
        saved = check_dev.rforge
        check_dev.rforge = fake
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                _, chk = check_dev.run_check(out, {"K": "v"})
        finally:
            check_dev.rforge = saved
        return calls, chk, out

    def test_a_network_failure_runs_once_more_and_the_second_result_is_judged(self):
        bad = envelope(warnings=["unable to access index for repository https://cran.r-project.org"])
        bad.update(status="warn", incomplete=False, output_format="json")
        good = clean(Path(__file__))
        calls, chk, out = self.drive([bad, good])
        self.assertEqual(len(calls), 2)
        self.assertIs(chk, good)
        self.assertEqual((out / "check-network.log").read_text(), "run 1")
        self.assertEqual((out / "check-network.json").read_text(), "1")
        self.assertEqual(calls[0], {"K": "v"})

    def test_a_real_failure_is_not_retried(self):
        bad = envelope(errors=["Running the tests in 'tests/testthat.R' failed"])
        calls, chk, out = self.drive([bad, clean(Path(__file__))])
        self.assertEqual(len(calls), 1)
        self.assertIs(chk, bad)
        self.assertFalse((out / "check-network.log").exists())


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
