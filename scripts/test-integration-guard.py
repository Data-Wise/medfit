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
