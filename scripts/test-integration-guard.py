import subprocess
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

import integration_guard as guard


class Guard(unittest.TestCase):
    def setUp(self):
        self.a = SimpleNamespace(
            pr=5,
            auto_created_pr=None,
            head="a" * 40,
            base="b" * 40,
            tree="c" * 40,
            branch="feature/x",
            check=["lint", "risk-tier"],
        )
        a = self.a
        self.p = {
            "number": a.pr,
            "headRepository": {"nameWithOwner": guard.REPO},
            "headRefName": a.branch,
            "baseRefName": "dev",
            "headRefOid": a.head,
            "baseRefOid": a.base,
            "state": "OPEN",
            "isDraft": False,
            "mergeable": "MERGEABLE",
            "mergeStateStatus": "CLEAN",
            "reviewThreads": {
                "pageInfo": {"hasNextPage": False},
                "nodes": [{"isResolved": True}],
            },
            "commits": {
                "nodes": [
                    {
                        "commit": {
                            "oid": a.head,
                            "statusCheckRollup": {"state": "SUCCESS"},
                        }
                    }
                ]
            },
            "potentialMergeCommit": {
                "tree": {"oid": a.tree},
                "parents": {"nodes": [{"oid": a.base}, {"oid": a.head}]},
            },
        }
        self.checks = [{"name": x, "state": "SUCCESS"} for x in a.check]

    def test_auto_scope(self):
        self.assertIn("Manual", guard.validate(self.a, self.p, self.checks))
        self.a.auto_created_pr = "https://github.com/Data-Wise/medfit/pull/5"
        self.assertIn("auto scope", guard.validate(self.a, self.p, self.checks))
        for branch in (
            "release/v1",
            "feature/release-1",
            "codex/hotfix",
            "main",
            "dev",
            "unknown/task",
        ):
            with (
                patch.object(self.a, "branch", branch),
                patch.dict(self.p, headRefName=branch),
                self.assertRaises(ValueError),
            ):
                guard.validate(self.a, self.p, self.checks)
        self.a.auto_created_pr += "0"
        with self.assertRaises(ValueError):
            guard.validate(self.a, self.p, self.checks)

    def test_skipped_job(self):
        skipped = {"name": "unrelated", "state": "SKIPPED"}
        guard.validate(self.a, self.p, [*self.checks, skipped])
        for check in self.a.check:
            skipped["name"] = check
            with self.assertRaises(ValueError):
                guard.validate(self.a, self.p, [*self.checks, skipped])

    def test_live(self):
        import json

        with (
            patch.object(guard, "local"),
            patch.object(guard, "run", return_value=json.dumps(self.checks)),
            patch.object(guard, "live") as read,
        ):
            read.side_effect = [self.p, self.p]
            guard.pre(self.a)
            for key in ("headRefOid", "baseRefOid", "body"):
                read.side_effect = [self.p, dict(self.p, **{key: "moved"})]
                with self.assertRaises(ValueError):
                    guard.pre(self.a)

    def test_reject(self):
        for k, v in {
            "number": 6,
            "headRefName": "other",
            "baseRefName": "main",
            "isDraft": True,
            "headRefOid": "new",
            "baseRefOid": "other",
            "mergeStateStatus": "BEHIND",
            "mergeable": "UNKNOWN",
            "state": "CLOSED",
        }.items():
            with self.subTest(key=k), self.assertRaises(ValueError):
                guard.validate(self.a, dict(self.p, **{k: v}), self.checks)
        for checks in (
            [],
            self.checks[:1],
            self.checks + [{"name": "extra", "state": "PENDING"}],
        ):
            with self.assertRaises(ValueError):
                guard.validate(self.a, self.p, checks)
        self.p["reviewThreads"]["nodes"][0]["isResolved"] = False
        with self.assertRaises(ValueError):
            guard.validate(self.a, self.p, self.checks)

    def test_post(self):
        c = {
            "oid": "d" * 40,
            "tree": {"oid": self.a.tree},
            "parents": {"nodes": [{"oid": self.a.base}]},
        }
        with (
            patch.object(
                guard, "live", return_value=dict(self.p, state="MERGED", mergeCommit=c)
            ),
            patch.object(guard, "local"),
        ):
            self.assertIn("blocked", guard.post(self.a))
            for key in ("tree", "parents"):
                with (
                    patch.dict(c, {key: {"oid": "wrong", "nodes": []}}),
                    self.assertRaisesRegex(ValueError, "MERGE-DRIFT"),
                ):
                    guard.post(self.a)

    def local_args(self):
        return SimpleNamespace(**dict(vars(self.a), check=None, local_risk=True))

    @staticmethod
    def rollup(state="SUCCESS", *nodes, more=False):
        return {
            "state": state,
            "contexts": {"pageInfo": {"hasNextPage": more}, "nodes": list(nodes)},
        }

    def test_local_risk_ci(self):
        a = self.local_args()
        tip = self.p["commits"]["nodes"][0]["commit"]
        ok = {"__typename": "CheckRun", "status": "COMPLETED", "conclusion": "SUCCESS"}
        ctx = {"__typename": "StatusContext", "state": "SUCCESS"}
        for r in (
            None,
            self.rollup(),
            self.rollup("SUCCESS", ok, ctx),
            self.rollup("SUCCESS", dict(ok, conclusion="SKIPPED")),
        ):
            with self.subTest(rollup=r):
                tip["statusCheckRollup"] = r
                self.assertIn("Manual", guard.validate(a, self.p, None))
        for r in (
            self.rollup("FAILURE"),
            self.rollup("PENDING"),
            self.rollup("SUCCESS", dict(ok, conclusion="FAILURE")),
            self.rollup("SUCCESS", dict(ok, status="IN_PROGRESS")),
            self.rollup("SUCCESS", dict(ctx, state="ERROR")),
            self.rollup("SUCCESS", more=True),
            {"state": "SUCCESS"},
        ):
            with self.subTest(rollup=r), self.assertRaises((ValueError, KeyError)):
                tip["statusCheckRollup"] = r
                guard.validate(a, self.p, None)
        tip["statusCheckRollup"] = None
        tip["oid"] = "moved"
        with self.assertRaises(ValueError):
            guard.validate(a, self.p, None)

    def test_hosted_rejects_null_rollup(self):
        self.p["commits"]["nodes"][0]["commit"]["statusCheckRollup"] = None
        with self.assertRaises((ValueError, TypeError)):
            guard.validate(self.a, self.p, self.checks)

    def test_local_risk_live(self):
        a = self.local_args()
        self.p["commits"]["nodes"][0]["commit"]["statusCheckRollup"] = None
        with (
            patch.object(guard, "local"),
            patch.object(guard, "run", side_effect=AssertionError("gh pr checks")),
            patch.object(guard, "risk") as risk,
            patch.object(guard, "live") as read,
        ):
            read.side_effect = [self.p, self.p]
            self.assertIn("Local risk", guard.pre(a))
            risk.assert_called_once_with(a, self.p)
            read.side_effect = [self.p, dict(self.p, body="moved")]
            with self.assertRaises(ValueError):
                guard.pre(a)
            risk.side_effect = ValueError("risk")
            read.side_effect = [self.p, self.p]
            with self.assertRaises(ValueError):
                guard.pre(a)

    def test_local_risk_command(self):
        a = self.local_args()
        seen = {}

        def fake(argv, **kw):
            seen.update(argv=argv, env=kw["env"], cwd=kw["cwd"])
            seen["paths"] = Path(argv[3]).read_bytes()
            seen["body"] = Path(argv[4]).read_text()
            seen["base"] = Path(argv[5]).read_text()

        calls = []

        def fake_run(*x):
            calls.append(x)
            if "HEAD^{tree}" in x:
                return a.tree
            return "/repo" if "rev-parse" in x else "base-list"

        self.p["body"] = "body text"
        with (
            patch.object(guard, "run", side_effect=fake_run),
            patch.object(guard.subprocess, "check_output", return_value=b"R/a.R\0") as diff,
            patch.object(guard.subprocess, "run", side_effect=fake),
        ):
            guard.risk(a, self.p)
            self.assertEqual(
                diff.call_args.args[0],
                ["git", "diff", "--no-renames", "--name-only", "-z", a.base, a.tree, "--"],
            )
            self.assertIn(("git", "show", f"{a.base}:tests/sim/risk-files.txt"), calls)
            self.assertEqual(seen["argv"][:3], ["Rscript", "--vanilla", "tests/sim/risk-tier.R"])
            self.assertEqual(
                (seen["paths"], seen["body"], seen["base"], seen["cwd"]),
                (b"R/a.R\0", "body text\n", "base-list\n", "/repo"),
            )
            self.assertEqual(seen["env"]["HEAD_REF"], "feature/x")
            self.assertEqual(seen["env"]["BASE_REF"], "dev")
            for bad in (dict(baseRefName="main"), dict(headRepository={"nameWithOwner": "x/y"})):
                with self.assertRaises(ValueError):
                    guard.risk(a, dict(self.p, **bad))
            with patch.object(
                guard.subprocess, "run", side_effect=subprocess.CalledProcessError(1, "Rscript")
            ), self.assertRaises(subprocess.CalledProcessError):
                guard.risk(a, self.p)

    def test_cli_modes(self):
        base = [sys.executable, guard.__file__, "pre", "5", "a" * 40, "b" * 40, "c" * 40]
        for extra in (
            ["--branch", "feature/x", "--local-risk", "--check", "lint"],
            ["--branch", "feature/x"],
            ["--local-risk"],
        ):
            with self.subTest(extra=extra):
                r = subprocess.run(base + extra, capture_output=True, text=True)
                self.assertEqual(r.returncode, 2, r.stderr)
        post = [sys.executable, guard.__file__, "post", "5", "a" * 40, "b" * 40, "c" * 40]
        r = subprocess.run(post + ["--local-risk"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 2, r.stderr)

    def test_authority_contract(self):
        for runtime in (".agents", ".claude"):
            text = Path(runtime, "skills/medfit-orchestrator/SKILL.md").read_text()
            for rule in (
                "Default to manual",
                "skip the separate merge approval prompt only for this run's own",
                "Otherwise require explicit merge approval",
                "No approval means stop",
                "integration_guard.py pre",
                "integration_guard.py post",
            ):
                self.assertIn(rule, text)
            self.assertNotIn("merge under the user's standing authorization", text)

    def test_argv(self):
        import shlex

        for runtime in (".agents", ".claude"):
            skill = Path(runtime, "skills/medfit-orchestrator/SKILL.md").read_text()
            (command,) = [
                part for part in skill.split(chr(96)) if part.startswith("gh pr merge ")
            ]
            self.assertEqual(
                shlex.split(command),
                [
                    "gh",
                    "pr",
                    "merge",
                    "$PR",
                    "--repo",
                    guard.REPO,
                    "--squash",
                    "--match-head-commit",
                    "$REVIEWED_SHA",
                ],
            )


if __name__ == "__main__":
    unittest.main()
