"""Exercise the local evidence shortcut without GitHub or R."""

import copy
import importlib.util
import json
import subprocess
import tempfile
import unittest
from contextlib import ExitStack, redirect_stdout
from datetime import datetime, timedelta, timezone
from io import StringIO
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "merge_evidence", Path(__file__).with_name("check-merge-evidence.py")
)
merge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(merge)

HEAD = "a" * 40
BASE = "b" * 40
TREE = "c" * 40
LANDED = "d" * 40
FIELDS = (
    "files",
    "fixtures",
    "helpers",
    "dependencies",
    "libraries",
    "toolchain",
    "platform",
    "blas",
    "options",
    "seed",
    "workers",
    "isolation",
)


class ScopeTests(unittest.TestCase):
    def test_exact_git_diff_allowlist(self):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=root, text=True
                ).strip()

            git("init", "--quiet", "--template=")
            git("config", "user.name", "Fixture")
            git("config", "user.email", "fixture@example.invalid")
            git("config", "core.filemode", "true")
            (root / "planning").mkdir()
            for name in (".STATUS", "planning/medfit-roadmap.md", "scripts.sh"):
                (root / name).write_text("original\n")
            git("add", "--all")
            base = git("commit-tree", git("write-tree"), "-m", "base")
            self.assertFalse(merge.docs_only(root, base, base))
            for name, change, allowed in (
                (".STATUS", "modify", True),
                ("planning/medfit-roadmap.md", "modify", True),
                ("planning/other.md", "add", False),
                ("scripts.sh", "modify", False),
                ("new.sh", "add", False),
                (".STATUS", "delete", False),
                (".STATUS", "execute", False),
                ("scripts.sh", "rename", False),
            ):
                with self.subTest(name=name, change=change):
                    git("read-tree", "--reset", "-u", base)
                    path = root / name
                    if change == "delete":
                        path.unlink()
                    elif change == "execute":
                        path.chmod(0o755)
                    elif change == "rename":
                        path.rename(root / "renamed.sh")
                    else:
                        path.write_text("changed\n")
                    git("add", "--all")
                    tree = git("write-tree")
                    self.assertIs(merge.docs_only(root, base, tree), allowed)

                    # read-tree restores tracked entries only.
                    if change == "add":
                        path.unlink()
                    if change == "rename":
                        (root / "renamed.sh").unlink()
                    git("read-tree", "--reset", "-u", base)

            git("config", "diff.ignoreSubmodules", "all")
            (root / ".STATUS").write_text("changed\n")
            git("add", ".STATUS")
            git("update-index", "--add", "--cacheinfo", f"160000,{base},hidden")
            self.assertFalse(merge.docs_only(root, base, git("write-tree")))


class PostTests(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        stack.enter_context(redirect_stdout(StringIO()))
        scratch = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        self.root = scratch / "source"
        self.root.mkdir()
        self.evidence = scratch / "evidence"
        self.evidence.mkdir(mode=0o700)
        self.args = SimpleNamespace(
            pr=42, head=HEAD, base=BASE, tree=TREE, full=False, evidence=self.evidence
        )
        self.live = {
            "state": "MERGED",
            "number": 42,
            "baseRefName": "dev",
            "headRefName": "codex/fix-docs",
            "headRefOid": HEAD,
            "headRepository": {"nameWithOwner": "Data-Wise/medfit"},
            "mergeCommit": {
                "oid": LANDED,
                "tree": {"oid": TREE},
                "parents": {"nodes": [{"oid": BASE}]},
            },
        }
        now = datetime.now(timezone.utc)
        environment = dict.fromkeys(FIELDS, "1" * 64)
        before = {
            "head": HEAD,
            "tree": TREE,
            "clean": True,
            "rforge_dirty": False,
            "unknowns": [],
            "captured_at": (now - timedelta(minutes=30)).isoformat(),
            "environment": environment,
        }
        after = {
            **before,
            "captured_at": (now - timedelta(minutes=20)).isoformat(),
        }
        self.current = {
            **copy.deepcopy(after),
            "head": LANDED,
            "captured_at": now.isoformat(),
        }
        self.receipt = {
            "version": 1,
            "head": HEAD,
            "base": BASE,
            "tree": TREE,
            "before": before,
            "after": after,
        }
        (self.evidence / "rforge.log").write_text("check-dev: PASS; tests passed\n")
        (self.evidence / "r-cmd-check.log").write_text("Status: OK\n")
        (self.evidence / "serial.log").write_text("runner stdout\n")
        (self.evidence / "rforge-source.log").write_text(
            f"--stdout--\n{HEAD}\n{TREE}\n"
        )
        (self.evidence / "source-run.log").write_text(
            "test_totals files=4 blocks=8 passed=11 failed=0 errors=0 warnings=0 skipped=1\n"
            f"source_end commit={HEAD} tree={TREE} source_state=clean source_eligible=yes\n"
            "run finish time=2026-12-15T12:00:00Z seconds=10 status=passed exit=0\n"
        )
        self.rehash()
        self.write()
        stack.enter_context(patch.object(merge.guard, "live", return_value=self.live))
        self.guard_local = stack.enter_context(patch.object(merge.guard, "local"))
        self.identity = stack.enter_context(
            patch.object(merge, "identity", return_value=[LANDED, TREE])
        )
        self.git = stack.enter_context(
            patch.object(merge, "git", side_effect=self.local_git)
        )
        self.scope = stack.enter_context(
            patch.object(merge, "docs_only", return_value=True)
        )
        self.snapshot = stack.enter_context(
            patch.object(merge, "snapshot", return_value=self.current)
        )
        self.docs = stack.enter_context(patch.object(merge, "check_docs"))
        self.full = stack.enter_context(patch.object(merge, "full_checks"))

    def local_git(self, root, *args):
        self.assertEqual(root, self.root)
        if args == ("rev-parse", "HEAD^"):
            return f"{BASE}\n".encode()
        if args in (
            ("status", "--porcelain", "-uall"),
            ("merge-base", "--is-ancestor", LANDED, "origin/dev"),
        ):
            return b""
        self.fail(f"unexpected Git command: {args}")

    def rehash(self):
        from hashlib import sha256

        names = (
            "rforge.log",
            "rforge-source.log",
            "r-cmd-check.log",
            "serial.log",
            "source-run.log",
        )
        self.receipt["artifacts"] = {
            name: sha256((self.evidence / name).read_bytes()).hexdigest()
            for name in names
        }

    def write(self):
        (self.evidence / "receipt.json").write_text(json.dumps(self.receipt))

    def fallback(self):
        merge.post(self.root, self.args)
        self.docs.assert_not_called()
        self.full.assert_called_once_with(self.root)
        self.assertEqual(self.guard_local.call_count, 2)

    def blocked(self):
        with self.assertRaisesRegex(ValueError, "MERGE-DRIFT"):
            merge.post(self.root, self.args)
        self.docs.assert_not_called()
        self.full.assert_not_called()

    def test_valid_shortcut_checks_ancestry_before_docs(self):
        merge.post(self.root, self.args)
        self.docs.assert_called_once_with(self.root)
        self.full.assert_not_called()
        self.git.assert_any_call(
            self.root, "merge-base", "--is-ancestor", LANDED, "origin/dev"
        )
        self.assertEqual(self.snapshot.call_count, 2)

    def test_force_full_does_not_use_receipt(self):
        self.args.full = True
        (self.evidence / "receipt.json").unlink()
        self.fallback()
        self.snapshot.assert_not_called()

    def test_fork(self):
        self.live["headRepository"]["nameWithOwner"] = "fork/medfit"
        self.fallback()

    def test_release(self):
        self.live["headRefName"] = "codex/release-0.24"
        self.fallback()

    def test_non_docs(self):
        self.scope.return_value = False
        self.fallback()

    def test_wrong_target(self):
        self.live["baseRefName"] = "main"
        self.blocked()

    def test_wrong_pr_head(self):
        self.live["headRefOid"] = BASE
        self.blocked()

    def test_wrong_checkout(self):
        self.identity.return_value = [HEAD, TREE]
        self.blocked()

    def test_wrong_tree(self):
        self.live["mergeCommit"]["tree"]["oid"] = BASE
        self.blocked()

    def test_wrong_squash_parent(self):
        self.live["mergeCommit"]["parents"]["nodes"][0]["oid"] = HEAD
        self.blocked()

    def test_wrong_local_parent(self):
        default_git = self.local_git
        self.git.side_effect = lambda root, *args: (
            f"{HEAD}\n".encode()
            if args == ("rev-parse", "HEAD^")
            else default_git(root, *args)
        )
        self.blocked()

    def test_landed_commit_missing_from_origin_dev(self):
        def check(root, *args):
            if args[:2] == ("merge-base", "--is-ancestor"):
                raise subprocess.CalledProcessError(1, ["git", *args])
            return self.local_git(root, *args)

        self.git.side_effect = check
        with self.assertRaises(subprocess.CalledProcessError):
            merge.post(self.root, self.args)
        self.docs.assert_not_called()
        self.full.assert_not_called()

    def test_dirty_checkout(self):
        default_git = self.local_git
        self.git.side_effect = lambda root, *args: (
            b" M .STATUS" if args[0] == "status" else default_git(root, *args)
        )
        self.blocked()

    def test_missing_receipt(self):
        (self.evidence / "receipt.json").unlink()
        self.fallback()

    def test_malformed_receipt(self):
        (self.evidence / "receipt.json").write_text("{")
        self.fallback()

    def test_missing_key(self):
        del self.receipt["before"]
        self.write()
        self.fallback()

    def test_old_receipt(self):
        for stage in ("before", "after"):
            moment = datetime.fromisoformat(self.receipt[stage]["captured_at"])
            self.receipt[stage]["captured_at"] = (
                moment - timedelta(hours=3)
            ).isoformat()
        self.write()
        self.fallback()

    def test_tampered_log(self):
        with (self.evidence / "serial.log").open("a") as handle:
            handle.write("changed\n")
        self.fallback()

    def test_unsafe_receipt_directory(self):
        self.evidence.chmod(0o755)
        self.fallback()

    def test_linked_receipt(self):
        path = self.evidence / "receipt.json"
        alternate = path.with_name("alternate.json")
        path.rename(alternate)
        path.symlink_to(alternate)
        self.fallback()

    def test_wrong_earlier_source_receipt(self):
        path = self.evidence / "source-run.log"
        text = path.read_text().replace("source_eligible=yes", "source_eligible=no")
        path.write_text(text)
        self.rehash()
        self.write()
        self.fallback()

    def test_parallel_source_receipt(self):
        with (self.evidence / "source-run.log").open("a") as handle:
            handle.write(
                "test_timing mode=parallel_requested file_wall_time=unavailable\n"
            )
        self.rehash()
        self.write()
        self.fallback()

    def test_wrong_rforge_source_receipt(self):
        (self.evidence / "rforge-source.log").write_text(
            f"--stdout--\n{BASE}\n{TREE}\n"
        )
        self.rehash()
        self.write()
        self.fallback()

    def test_changed_fingerprint(self):
        self.current["environment"]["blas"] = "2" * 64
        self.fallback()

    def test_worker_mismatch(self):
        self.current["environment"]["workers"] = "2" * 64
        self.fallback()

    def test_incomplete_fingerprints(self):
        del self.current["environment"]["libraries"]
        self.fallback()

    def test_dirty_rforge_fingerprint(self):
        self.current["rforge_dirty"] = True
        self.fallback()

    def test_changed_fingerprint_after_docs_requires_full(self):
        changed = copy.deepcopy(self.current)
        changed["environment"]["files"] = "2" * 64
        self.snapshot.side_effect = [self.current, changed]
        merge.post(self.root, self.args)
        self.docs.assert_called_once_with(self.root)
        self.full.assert_called_once_with(self.root)

    def test_failed_docs_blocks_integration(self):
        self.docs.side_effect = subprocess.CalledProcessError(1, ["Rscript"])
        with self.assertRaises(subprocess.CalledProcessError):
            merge.post(self.root, self.args)
        self.full.assert_not_called()


if __name__ == "__main__":
    unittest.main(verbosity=2)
