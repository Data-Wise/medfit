#!/usr/bin/env python3
"""Exercise publication ownership, retries and asset provenance."""

import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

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
            ("push", "refs/heads/dev"),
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
