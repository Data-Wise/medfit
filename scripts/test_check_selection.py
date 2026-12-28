"""Offline contract fixtures. Never use the developer checkout as a fixture."""

import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "scripts/check_selection.py"
FIELDS = [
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
]
TOKEN = "f" * 64


class Selection(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.repo = Path(temp.name).resolve()
        self.git("init", "-q")
        self.write("tests/sim/risk-files.txt", "R/sem-ml.R\n")
        self.write("R/sem-ml.R", "old")
        self.write("scripts/README.md", "old")
        self.commit()
        base = self.git("rev-parse", "HEAD")
        self.write(".STATUS", "new")
        self.write("planning/board.md", "board")
        self.commit()
        self.request = {
            "version": 1,
            "policy": "v1",
            "base": base,
            "target": "dev",
            "event": "open",
            "stage": "final",
            "worktree": hashlib.sha256(str(self.repo).encode()).hexdigest(),
            "environment": dict.fromkeys(FIELDS, TOKEN),
            "requests": [],
        }
        self.refresh()

    def git(self, *args):
        return subprocess.check_output(
            [
                "git",
                "-c",
                "user.name=Fixture",
                "-c",
                "user.email=fixture",
                "-c",
                "commit.gpgsign=false",
                *args,
            ],
            cwd=self.repo,
            text=True,
        ).strip()

    def write(self, name, value):
        path = self.repo / name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(value)

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "fixture")

    def refresh(self):
        self.request.update(
            head=self.git("rev-parse", "HEAD"),
            tree=self.git("rev-parse", "HEAD^{tree}"),
            changes=[
                [line[0], line[2:]]
                for line in self.git(
                    "diff",
                    "--no-renames",
                    "--name-status",
                    self.request["base"],
                    "HEAD",
                ).splitlines()
            ],
        )

    def invoke(self, code=0, raw=None):
        path = self.repo / ".git/request.json"
        results = []
        for host in ("codex", "claude"):
            path.write_text(
                raw if raw is not None else json.dumps(dict(self.request, host=host))
            )
            for _ in range(2):
                p = subprocess.run(
                    [sys.executable, "-B", str(CLI), "--input", str(path)],
                    cwd=self.repo,
                    capture_output=True,
                    check=False,
                )
                self.assertEqual(p.returncode, code, (p.stdout[:250], p.stderr))
                results.append(p.stdout)
        self.assertEqual(len(set(results)), 1)
        if code == 1:
            self.assertEqual(results[0], b"")
            return
        self.report = json.loads(results[0])
        self.checks = self.report["checks"]
        self.assertEqual(bool(self.report["unknowns"]), code == 2)
        seen = set()
        for c in self.checks:
            self.assertTrue(set(c["requires"]) <= seen)
            self.assertTrue(c["reason"] and c["rule"] and c["origins"])
            seen.add(c["id"])
        return seen

    def test_planning(self):
        expected = {
            "docs",
            "focused",
            "check-dev",
            "full",
            "reports",
            "review",
            "risk",
            "guard",
        }
        self.assertEqual(self.invoke(), expected)
        self.request["changes"].reverse()
        self.assertEqual(self.invoke(), expected)

    def test_invalid(self):
        for payload in ("{", '{"version":1,"version":1}', "[]"):
            self.invoke(1, payload)
        for key, value in [
            ("version", 2),
            ("requests", ["sh -c secret"]),
            ("command", "secret"),
        ]:
            with patch.dict(self.request, {key: value}):
                self.invoke(1)

    def test_incomplete(self):
        for key in ("base", "head", "tree", "worktree"):
            with patch.dict(self.request, {key: "a" * len(self.request[key])}):
                self.assertIn("full", self.invoke(2))
        self.write("dirty", "x")
        self.invoke(2)

    def test_empty(self):
        self.request.update(base=self.request["head"], changes=[])
        self.invoke()
        self.request.pop("base")
        self.invoke(2)

    def test_path(self):
        path = "planning/a b\nc.md"
        self.write(path, "new")
        self.commit()
        self.request.update(
            head=self.git("rev-parse", "HEAD"),
            tree=self.git("rev-parse", "HEAD^{tree}"),
        )
        self.request["changes"].append(["A", path])
        checks = self.invoke()
        self.assertNotIn("oracle", checks)
        self.assertIn("qa", checks)

    def test_nested_build_inputs(self):
        for path in ("pkgdown/Makevars.win", "planning/configure.md"):
            with self.subTest(path=path):
                self.request["base"] = self.request["head"]
                self.write(path, "build")
                self.commit()
                self.refresh()
                self.assertIn("qa", self.invoke())

    def test_site(self):
        self.write("pkgdown/extra.scss", "css")
        self.commit()
        self.refresh()
        self.assertTrue({"links", "accessibility", "full"} <= self.invoke())
        self.assertIn(
            "--site", next(c for c in self.checks if c["id"] == "check-dev")["command"]
        )

    def test_site_script(self):
        self.write("scripts/fix-pkgdown-404.R", "x <- 1")
        self.commit()
        self.refresh()
        self.assertTrue({"links", "qa"} <= self.invoke())
        self.assertIn(
            "--site", next(c for c in self.checks if c["id"] == "check-dev")["command"]
        )

    def test_help_text_and_news_need_no_site_build(self):
        for path in ("NEWS.md", "man/x.Rd"):
            with self.subTest(path=path):
                self.request["base"] = self.request["head"]
                self.write(path, "text")
                self.commit()
                self.refresh()
                self.assertNotIn("links", self.invoke())
                self.assertNotIn(
                    "--site", next(c for c in self.checks if c["id"] == "check-dev")["command"]
                )

    def test_guide(self):
        self.write("scripts/README.md", "updated")
        self.commit()
        self.refresh()
        self.assertNotIn("qa", self.invoke())
        (self.repo / "scripts/README.md").chmod(0o755)
        self.commit()
        self.refresh()
        self.assertIn("qa", self.invoke())
        self.write("scripts/run.sh", "run")
        self.commit()
        self.refresh()
        self.assertIn("qa", self.invoke())

    def test_rename(self):
        for old, new in [("sem-ml", "x"), ("x", "sem-ml")]:
            self.git("mv", "R/" + old + ".R", "R/" + new + ".R")
            self.commit()
            self.refresh()
            self.assertTrue(
                {"oracle", "qa", "risk-checklist", "simulations", "docs", "full"}
                <= self.invoke()
            )
            if old == "sem-ml":
                self.request["base"] = self.request["head"]
        self.request["stage"] = "pre-docs"
        self.assertNotIn("full", self.invoke())
        self.assertIn("lint", self.invoke())

    def test_events(self):
        self.request["event"] = "run-qc"
        self.assertEqual(
            {x for x in self.invoke() if x.startswith("qc-")},
            {"qc-drift", "qc-reliability", "qc-rest-1", "qc-rest-2", "qc-rest-3"},
        )
        self.request.update(event="open", target="main")
        self.assertTrue(
            {
                "release",
                "dependents",
                "coverage",
                "reliability",
                "rest",
                "full",
                "no-suggests",
            }
            <= self.invoke()
        )
        self.request.update(target="dev", event="merge", stage="post")
        self.assertTrue({"parent-tree", "full", "check-dev"} <= self.invoke())
        self.request["base"] = self.request["head"]
        self.invoke(2)

    def test_overlap(self):
        self.request["requests"] = ["quick", "quick-source", "full", "full"]
        self.invoke()
        self.assertEqual(sum(c["id"] == "full" for c in self.checks), 1)
        self.assertEqual(
            len(next(c for c in self.checks if c["id"] == "full")["origins"]), 3
        )
        for c in self.checks:
            self.assertEqual(
                c.get("contained_by"), "quick" if c["id"] == "quick-source" else None
            )
        for field in FIELDS:
            with patch.dict(self.request["environment"], {field: None}):
                self.invoke(2)
                self.assertEqual(sum(c["id"] == "full" for c in self.checks), 3)

    def test_isolated_purposes(self):
        self.request["requests"] = ["full", "independent-full", "quick-source"]
        self.invoke()
        self.assertEqual(len([c for c in self.checks if c["id"] == "full"]), 2)
        self.assertFalse(any("contained_by" in c for c in self.checks))

    def test_checkout_changed_during_inspection(self):
        import check_selection as cs

        q = dict(self.request, host="claude")
        first = (q["head"], q["tree"], True, q["changes"], q["base"])
        second = (*first[:2], False, *first[3:])
        with (
            patch.object(cs, "snapshot", side_effect=[first, second]),
            patch.object(cs, "git", side_effect=[b"", b"R/x.R", b"R/x.R"]),
        ):
            self.assertIn("changed", cs.inventory(q)["unknowns"])

    def test_read_only(self):
        import contextlib

        import check_selection as cs

        def files():
            return {p: p.read_bytes() for p in self.repo.rglob("*") if p.is_file()}

        before = files()
        with (
            contextlib.chdir(self.repo),
            patch("socket.socket", side_effect=AssertionError),
            patch("subprocess.run", wraps=subprocess.run) as calls,
        ):
            result = cs.inventory(dict(self.request, host="codex"))
        self.assertFalse(result["unknowns"])
        self.assertEqual(before, files())
        for call in calls.call_args_list:
            command = call.args[0]
            self.assertEqual(tuple(command[: len(cs._GIT_PREFIX)]), cs._GIT_PREFIX)
            self.assertIn(
                command[len(cs._GIT_PREFIX)],
                {
                    "diff",
                    "status",
                    "merge-base",
                    "rev-parse",
                    "cat-file",
                    "ls-tree",
                    "rev-list",
                },
            )
            self.assertEqual(call.kwargs["env"]["GIT_NO_LAZY_FETCH"], "1")

    def test_malformed_and_redaction(self):
        for raw in [
            '{"untrusted":"secret"}',
            json.dumps(dict(self.request, host="codex", changes=[["M", "../secret"]])),
        ]:
            self.invoke(1, raw)
        self.request["environment"]["seed"] = "secret"
        self.invoke(1)

    def test_binary_guide(self):
        self.write("scripts/README.md", "bad\x00")
        self.commit()
        self.refresh()
        self.assertIn("qa", self.invoke())

    def test_disagreement(self):
        self.request["changes"] = [["A", "mystery"]]
        self.assertTrue(
            {"manual", "risk-checklist", "full", "links", "oracle"} <= self.invoke(2)
        )
        self.assertIn("diff", self.report["disagreements"])

    def test_policy_sources(self):
        gates = (ROOT / ".claude/agents/medfit-gates.md").read_text()
        for cmd in (
            "python3.12 scripts/check-dev.py",
            "scripts/check-local.sh --full-tests",
        ):
            self.assertIn(cmd, gates)
        for name in (
            "R-CMD-check",
            "lint",
            "test-coverage",
            "risk-tier",
            "gates",
            "pkgdown",
            "qc-monthly",
        ):
            policy = (ROOT / ".github/workflows" / (name + ".yaml")).read_text()
            target = "dev" if name == "qc-monthly" else "main"
            self.assertIn("  pull_request:\n    branches: [" + target, policy, name)
        self.write(".github/workflows/gates.yaml", "changed")
        self.commit()
        self.refresh()
        self.assertIn("manual", self.invoke(2))
        self.assertIn("policy-change", self.report["disagreements"])

    def test_same_tree_new_commit(self):
        self.invoke()
        prior = self.report
        self.git("commit", "--allow-empty", "-qm", "squash")
        self.request.update(base=prior["head"], event="merge", stage="post")
        self.refresh()
        self.assertTrue({"full", "parent-tree", "check-dev"} <= self.invoke())
        self.assertEqual(prior["tree"], self.report["tree"])
        self.assertNotEqual(prior["head"], self.report["head"])

    def test_release_jobs(self):
        self.request["target"] = "main"
        self.invoke()
        jobs = {c["id"] for c in self.checks if c["scope"] == "hosted"}
        self.assertEqual(len(jobs), 22)
        self.assertIn("pkgdown", jobs)
        self.assertTrue(jobs <= set(self.checks[-1]["requires"]))

    def test_launch_instructions(self):
        for host in (".agents", ".claude"):
            doc = (ROOT / host / "skills/medfit-orchestrator/SKILL.md").read_text()
            self.assertIn("python3.12 scripts/check_selection.py --input", doc)
            self.assertIn("Keep normal verification", doc)

    def test_unavailable_inspection(self):
        import check_selection as cs

        for error in (
            FileNotFoundError(),
            subprocess.TimeoutExpired("git", 3),
            subprocess.CalledProcessError(1, "git"),
        ):
            with patch.object(cs, "git", side_effect=error):
                for host in ("codex", "claude"):
                    report = cs.inventory(dict(self.request, host=host))
                    self.assertIn("checkout", report["unknowns"])
                    self.assertTrue(
                        {"manual", "full", "guard", "check-dev"}
                        <= {c["id"] for c in report["checks"]}
                    )

    def test_invalid_options(self):
        result = subprocess.run(
            [sys.executable, str(CLI), "--secret"], check=False, capture_output=True
        )
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, b"")
        self.assertNotIn(b"secret", result.stderr)
