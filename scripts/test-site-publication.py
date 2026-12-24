#!/usr/bin/env python3
"""Exercise publication ownership, retries and asset provenance."""

import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).with_name("site-publication.py")
SPEC = importlib.util.spec_from_file_location("site_publication", SCRIPT)
publication = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(publication)


class PublicationTests(unittest.TestCase):
    def test_release_and_manual_tag_cannot_publish(self):
        for event, ref in (
            ("release", "refs/tags/v0.23.0"),
            ("workflow_dispatch", "refs/tags/v0.23.0"),
            ("pull_request", "refs/heads/main"),
            ("pull_request", "refs/heads/dev"),
        ):
            with self.subTest(event=event, ref=ref), self.assertRaises(ValueError):
                publication.current(event, ref, "1" * 40)

    def test_queued_writer_refuses_stale_sha_and_manual_can_recover(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=root, text=True, stderr=subprocess.PIPE
                ).strip()

            git("init", "--quiet", "--initial-branch=main", "--template=")
            git("config", "user.name", "Fixture")
            git("config", "user.email", "fixture@example.invalid")
            git("init", "--quiet", "--bare", "--template=", "remote.git")
            git("remote", "add", "origin", str(root / "remote.git"))
            git("commit", "--quiet", "--allow-empty", "-m", "first")
            before = git("rev-parse", "HEAD")
            git("branch", "dev")
            git("push", "--quiet", "origin", "main", "dev")
            git("commit", "--quiet", "--allow-empty", "-m", "second")
            after = git("rev-parse", "HEAD")
            git("push", "--quiet", "origin", "main")

            def admit(event, ref, sha):
                return subprocess.run(
                    ["python3", str(SCRIPT), "current", event, ref, sha],
                    cwd=root,
                    check=False,
                    capture_output=True,
                    text=True,
                )

            stale = admit("push", "refs/heads/main", before)
            self.assertNotEqual(stale.returncode, 0)
            self.assertIn("source branch moved", stale.stderr)
            recovery = admit("workflow_dispatch", "refs/heads/main", after)
            self.assertEqual(recovery.returncode, 0, recovery.stderr)
            self.assertEqual(recovery.stdout.strip(), "root")
            git("checkout", "--quiet", "dev")
            preview = admit("workflow_dispatch", "refs/heads/dev", before)
            self.assertEqual(preview.returncode, 0, preview.stderr)
            self.assertEqual(preview.stdout.strip(), "dev")

    def test_dev_push_is_admitted_and_superseded_only_for_dev_push(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=root, text=True, stderr=subprocess.PIPE
                ).strip()

            git("init", "--quiet", "--initial-branch=main", "--template=")
            git("config", "user.name", "Fixture")
            git("config", "user.email", "fixture@example.invalid")
            git("init", "--quiet", "--bare", "--template=", "remote.git")
            git("remote", "add", "origin", str(root / "remote.git"))
            git("commit", "--quiet", "--allow-empty", "-m", "first")
            git("branch", "dev")
            git("push", "--quiet", "origin", "main", "dev")
            old = git("rev-parse", "HEAD")
            git("checkout", "--quiet", "dev")
            (root / "NEWS.md").write_text("second\n")
            git("add", "NEWS.md")
            git("commit", "--quiet", "-m", "second")
            new = git("rev-parse", "HEAD")
            git("push", "--quiet", "origin", "dev")
            git("checkout", "--quiet", "main")
            git("commit", "--quiet", "--allow-empty", "-m", "third")
            git("push", "--quiet", "origin", "main")

            def admit(event, ref, sha):
                return subprocess.run(
                    ["python3", str(SCRIPT), "current", event, ref, sha],
                    cwd=root,
                    check=False,
                    capture_output=True,
                    text=True,
                )

            # A dev push at the tip is admitted as dev.
            git("checkout", "--quiet", "dev")
            tip = admit("push", "refs/heads/dev", new)
            self.assertEqual(tip.returncode, 0, tip.stderr)
            self.assertEqual(tip.stdout.strip(), "dev")
            # A superseded dev push is skipped, not failed.
            skipped = admit("push", "refs/heads/dev", old)
            self.assertEqual(skipped.returncode, 0, skipped.stderr)
            self.assertEqual(skipped.stdout.strip(), "superseded")
            # Planted control: the same state is an error for every other writer.
            moved_main = admit("push", "refs/heads/main", old)
            self.assertEqual(moved_main.returncode, 1)
            self.assertIn("source branch moved", moved_main.stderr)
            self.assertNotIn("superseded", moved_main.stdout)
            manual_main = admit("workflow_dispatch", "refs/heads/main", old)
            self.assertEqual(manual_main.returncode, 1)
            manual_dev = admit("workflow_dispatch", "refs/heads/dev", old)
            self.assertEqual(manual_dev.returncode, 1)
            self.assertIn("source branch moved", manual_dev.stderr)
            self.assertNotIn("superseded", manual_dev.stdout)
            # A dev push at the tip with another checkout is a broken runner.
            git("checkout", "--quiet", "main")
            mismatch = admit("push", "refs/heads/dev", new)
            self.assertEqual(mismatch.returncode, 1)
            self.assertIn("checkout does not match", mismatch.stderr)
            # An unreachable remote stays an error for a dev push.
            git("remote", "set-url", "origin", str(root / "missing.git"))
            unreachable = admit("push", "refs/heads/dev", new)
            self.assertEqual(unreachable.returncode, 1)
            self.assertNotIn("superseded", unreachable.stdout)

    def test_ignored_only_newer_commits_do_not_supersede_a_dev_push(self):
        # A push that changes only paths-ignore files starts no run. If it superseded
        # the run in progress, nothing would publish that run's documentation.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "origin"
            root.mkdir()

            def git(*args, cwd=root):
                return subprocess.check_output(
                    ["git", *args], cwd=cwd, text=True, stderr=subprocess.PIPE
                ).strip()

            git("init", "--quiet", "--initial-branch=dev", "--template=")
            git("config", "user.name", "Fixture")
            git("config", "user.email", "fixture@example.invalid")
            git("config", "uploadpack.allowAnySHA1InWant", "true")

            def commit(name):
                path = root / name
                path.parent.mkdir(exist_ok=True, parents=True)
                path.write_text(path.read_text() + "x" if path.exists() else "x")
                git("add", "--all")
                git("commit", "--quiet", "-m", name)
                return git("rev-parse", "HEAD")

            sha = commit("NEWS.md")
            # The runner has a depth-1 checkout of the pushed commit.
            runner = Path(tmp) / "runner"
            git("clone", "--quiet", "--depth=1", root.as_uri(), str(runner), cwd=tmp)

            def admit(event="push"):
                run = subprocess.run(
                    ["python3", str(SCRIPT), "current", event, "refs/heads/dev", sha],
                    cwd=runner, check=False, capture_output=True, text=True,
                )
                return run.returncode, run.stdout.strip()

            for name in ("planning/a.md", "tests/testthat/b.R", ".claude/c.md", "tasks/d.md", ".STATUS"):
                commit(name)
                with self.subTest(name=name):
                    self.assertEqual(admit(), (0, "dev"))
            self.assertEqual(admit("workflow_dispatch"), (1, ""))
            # Names that only start like an ignored path are rendered or unknown: superseded.
            before = git("rev-parse", "HEAD")
            for name in ("planning.md", ".STATUS.md", "vignettes/planning/e.qmd"):
                git("reset", "--quiet", "--hard", before)
                commit(name)
                with self.subTest(name=name):
                    self.assertEqual(admit(), (0, "superseded"))
            # A file moved out of an ignored folder changes the site.
            git("reset", "--quiet", "--hard", before)
            git("mv", "planning/a.md", "guide.md")
            git("commit", "--quiet", "-m", "move")
            self.assertEqual(admit(), (0, "superseded"))

    def test_unlisted_event_and_branch_pairs_are_refused_at_the_tip(self):
        # At the tip, every pair outside the table must fail on admission, not on
        # a later check, so a widened table cannot pass unnoticed.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=root, text=True, stderr=subprocess.PIPE
                ).strip()

            git("init", "--quiet", "--initial-branch=main", "--template=")
            git("config", "user.name", "Fixture")
            git("config", "user.email", "fixture@example.invalid")
            git("init", "--quiet", "--bare", "--template=", "remote.git")
            git("remote", "add", "origin", str(root / "remote.git"))
            git("commit", "--quiet", "--allow-empty", "-m", "first")
            git("branch", "dev")
            git("branch", "topic")
            git("push", "--quiet", "origin", "main", "dev", "topic")
            sha = git("rev-parse", "HEAD")
            for event, ref in (
                ("pull_request", "refs/heads/main"),
                ("pull_request", "refs/heads/dev"),
                ("push", "refs/heads/topic"),
                ("workflow_dispatch", "refs/heads/topic"),
                ("push", "refs/tags/v0.24.2"),
            ):
                with self.subTest(event=event, ref=ref):
                    run = subprocess.run(
                        ["python3", str(SCRIPT), "current", event, ref, sha],
                        cwd=root,
                        check=False,
                        capture_output=True,
                        text=True,
                    )
                    self.assertEqual(run.returncode, 1)
                    self.assertIn("can publish", run.stderr)
                    self.assertEqual(run.stdout, "")

    def test_suffix_ref_does_not_hide_the_tip_and_bad_sha_is_refused(self):
        # ls-remote matches refs by suffix: x/refs/heads/dev must not alter the answer.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=root, text=True, stderr=subprocess.PIPE
                ).strip()

            git("init", "--quiet", "--initial-branch=main", "--template=")
            git("config", "user.name", "Fixture")
            git("config", "user.email", "fixture@example.invalid")
            git("init", "--quiet", "--bare", "--template=", "remote.git")
            git("remote", "add", "origin", str(root / "remote.git"))
            git("commit", "--quiet", "--allow-empty", "-m", "first")
            git("branch", "dev")
            git("branch", "x/refs/heads/dev")
            git("branch", "x/refs/heads/main")
            git("push", "--quiet", "origin", "main", "dev", "x/refs/heads/dev",
                "x/refs/heads/main")
            git("checkout", "--quiet", "dev")
            git("commit", "--quiet", "--allow-empty", "-m", "second")
            new = git("rev-parse", "HEAD")
            git("push", "--quiet", "origin", "dev")
            git("checkout", "--quiet", "main")
            main_tip = git("rev-parse", "HEAD")

            def admit(event, ref, sha):
                return subprocess.run(
                    ["python3", str(SCRIPT), "current", event, ref, sha],
                    cwd=root,
                    check=False,
                    capture_output=True,
                    text=True,
                )

            git("checkout", "--quiet", "dev")
            tip = admit("push", "refs/heads/dev", new)
            self.assertEqual((tip.returncode, tip.stdout.strip()), (0, "dev"), tip.stderr)
            git("checkout", "--quiet", "main")
            root_tip = admit("push", "refs/heads/main", main_tip)
            self.assertEqual(
                (root_tip.returncode, root_tip.stdout.strip()), (0, "root"), root_tip.stderr
            )
            for sha in ("nonsense", "", "A" * 40, "1" * 39):
                with self.subTest(sha=sha):
                    bad = admit("push", "refs/heads/dev", sha)
                    self.assertEqual(bad.returncode, 1)
                    self.assertEqual(bad.stdout, "")

    def test_listing_must_hold_one_exact_well_formed_tip(self):
        # Rows git cannot normally produce are still refused, for every writer.
        tip, other = "a" * 40, "b" * 40
        ref = "refs/heads/dev"

        def answer(listing, head=tip):
            def fake(argv, **_):
                return listing if argv[1] == "ls-remote" else head + "\n"

            return fake

        def call(event, sha, listing):
            with mock.patch.object(
                publication.subprocess, "check_output", answer(listing)
            ):
                return publication.current(event, ref, sha)

        # Control: a clean listing is admitted.
        self.assertEqual(call("push", tip, f"{tip}\t{ref}\n"), "dev")
        self.assertEqual(call("workflow_dispatch", tip, f"{tip}\t{ref}\n"), "dev")
        # A suffix-only match is not the branch: no rows is an error, not a skip.
        for listing in (
            f"{other}\tx/{ref}\n",
            "",
            f"{tip}\t{ref}\textra\n",
            f"{tip}\t{ref}\n{tip}\t{ref}\n",
            f"{other}\t{ref}\n{tip}\t{ref}\n",
            f"{tip.upper()}\t{ref}\n",
            f"{'a' * 39}\t{ref}\n",
            f"{'a' * 41}\t{ref}\n",
        ):
            for event in ("push", "workflow_dispatch"):
                with self.subTest(listing=listing, event=event):
                    with self.assertRaisesRegex(ValueError, "expected one tip"):
                        call(event, tip, listing)
        # A run SHA that merely starts with 40 hex digits is not a SHA.
        for sha in (tip + "0", tip + "\n", " " + tip, tip.upper()):
            with self.subTest(sha=sha), self.assertRaisesRegex(ValueError, "full source SHA"):
                call("push", sha, f"{other}\t{ref}\n")

    def test_dev_version_cannot_go_to_root(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name in publication.ASSETS:
                asset = root / name
                asset.parent.mkdir(exist_ok=True, parents=True)
                asset.write_text("fixture")
            (root / "index.html").write_text(
                '<small class="nav-text example">0.24.2.9000</small>'
            )
            args = ["python3", str(SCRIPT), "stamp", str(root), "1" * 40, "0.24.2.9000"]
            refused = subprocess.run(
                [*args, "root"], check=False, capture_output=True, text=True
            )
            self.assertEqual(refused.returncode, 1)
            self.assertIn("release version", refused.stderr)
            allowed = subprocess.run(
                [*args, "dev"], check=False, capture_output=True, text=True
            )
            self.assertEqual(allowed.returncode, 0, allowed.stderr)

    def test_marker_binds_release_assets_and_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name in publication.ASSETS:
                asset = root / name
                asset.parent.mkdir(exist_ok=True, parents=True)
                asset.write_text("fixture")
            (root / "index.html").write_text(
                '<small class="nav-text example">0.23.1</small>'
            )
            sha = "1" * 40

            def run(mode, source=sha, dest="root", version="0.23.1"):
                return subprocess.run(
                    ["python3", str(SCRIPT), mode, str(root), source, version, dest],
                    check=False,
                    capture_output=True,
                    text=True,
                )

            stamped = run("stamp")
            self.assertEqual(stamped.returncode, 0, stamped.stderr)
            marker = json.loads((root / publication.MANIFEST).read_text())
            self.assertEqual(marker["source"], sha)
            self.assertEqual(run("verify").returncode, 0)
            self.assertNotEqual(run("verify", source="2" * 40).returncode, 0)
            self.assertNotEqual(run("verify", dest="dev").returncode, 0)
            self.assertNotEqual(run("verify", version="0.23.0").returncode, 0)
            (root / "pkgdown.js").write_text("different bytes")
            self.assertNotEqual(run("verify").returncode, 0)
            (root / publication.MANIFEST).unlink()
            self.assertNotEqual(run("verify").returncode, 0)


if __name__ == "__main__":
    unittest.main()
