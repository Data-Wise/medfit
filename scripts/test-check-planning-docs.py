"""Fixtures for scripts/check-planning-docs.py: each rule catches a planted defect and leaves correct text alone."""

import contextlib
import importlib.util
import io
import subprocess
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("planning", Path(__file__).with_name("check-planning-docs.py"))
planning = importlib.util.module_from_spec(spec)
spec.loader.exec_module(planning)


class HoldClaims(unittest.TestCase):
    def stale(self, text, merged=("635",)):
        return [n for n, _ in planning.stale_holds(text, set(merged))]

    def test_a_merged_pr_called_on_hold_is_stale(self):
        for text in (
            "CRAN and PR #635 stay on hold.",
            "PR #635 stays shelved.",
            "Keep #635 on hold.",
            "CRAN submission and #635 remain\non hold.",
            "8. On hold: CRAN submission and [#635](https://github.com/Data-Wise/medfit/pull/635).",
            "PR #635 is parked.",
            "PR #635 is on hold until Friday.",
            "PR #635 on hold (see the plan).",
            "#846 merged, #635 stays on hold.",
            "**On hold**: #635",
            "PR #635 (lavaan 0.7.4 support) is on hold.",
            "#999 and #635 are on hold.",
            "#635 and #999 are on hold.",
        ):
            self.assertEqual(self.stale(text), ["635"], text)

    def test_correct_text_passes(self):
        for text in (
            "CRAN and PR #635 stay on hold.".replace("635", "999"),  # not merged
            "#635 merged. CRAN stays on hold.",
            "#635 is no longer on hold.",
            "CRAN is on hold; #635 shipped.",
            "#635 merged on 2026-12-28, CRAN stays on hold.",
            "#635 (merged 2026-12-28), CRAN on hold.",
            "PR #635 was on hold until 2026-12-28.",
            "#635 is not on hold.",
            "#845 builds on #635 while CRAN is on hold.",
            "- a fix, #635\n- CRAN: on hold",
            "All checks are green (CRAN on hold), and this version has a new estimator, the scaled test and the fix #635.",
            "CRAN is on hold pending tests of #635.",
            "PR #635 held up well in testing.",
            "Next: release with #635, CRAN stays on hold.",
            "[#635](https://github.com/Data-Wise/probmed/pull/635) stays on hold.",
            "The probmed PR [probmed#635](https://example.org/635) stays on hold.",
        ):
            self.assertEqual(self.stale(text), [], text)


class CurrentText(unittest.TestCase):
    def test_only_the_current_part_of_each_file_is_read(self):
        old = "CRAN and #635 stay on hold."
        cases = {
            ".STATUS": (f"# new entry\n{old}\n\n# old entry\nx\n", f"# new\nx\n\n# old\n{old}\n"),
            "planning/TODOS.md": (f"- [ ] CRAN and\n  #635 stay on hold.\n- [x] done\n", f"- [x] {old}\n"),
            "planning/medfit-roadmap.md": (
                f"## Current board\n\n### Now\n{old}\n\n### Before\nx\n",
                f"{old}\n## Current board\n\n### Now\nx\n\n### Before\n{old}\n"),
            "CLAUDE.md": (f"**Release plan:** x. {old}\n", f"**Historical plan record:** {old}\n"),
        }
        for name, (now, history) in cases.items():
            self.assertTrue(planning.stale_holds(planning.current(name, now), {"635"}), name)
            self.assertFalse(planning.stale_holds(planning.current(name, history), {"635"}), name)

    def test_the_status_field_next_is_current(self):
        text = "# new\nx\n\n# old\ny\n\nnext: Keep #635 on hold.\n"
        self.assertTrue(planning.stale_holds(planning.current(".STATUS", text), {"635"}))

    def test_a_roadmap_without_a_board_is_an_error(self):
        with self.assertRaises(ValueError):
            planning.current("planning/medfit-roadmap.md", "## Another heading\n")


class Paths(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        for name in ("R/fit-glm.R", "R/sem-ml.R", "planning/TODOS.md", "planning/specs/A.md"):
            (self.root / name).parent.mkdir(parents=True, exist_ok=True)
            (self.root / name).write_text("")

    def tearDown(self):
        self.tmp.cleanup()

    def missing(self, text, name="CLAUDE.md"):
        return planning.missing_paths(text, name, self.root)

    def test_missing_files_are_found(self):
        self.assertEqual(self.missing("see `R/gone.R` and `planning/PLAN-gone-*.md`"),
                         ["R/gone.R", "planning/PLAN-gone-*.md"])
        self.assertEqual(self.missing("`./scripts/gone.py`"), ["scripts/gone.py"])
        self.assertEqual(self.missing("[x](planning/gone.md#part)"), ["planning/gone.md"])
        self.assertEqual(self.missing("[x](gone.md) and [y](specs/A.md)", "planning/README.md"), ["planning/gone.md"])
        self.assertEqual(self.missing('`python3 scripts/gone.py --site` and [x](planning/gone.md "t")'),
                         ["scripts/gone.py", "planning/gone.md"])
        self.assertEqual(self.missing("```\nR/\n├── fit-glm.R, gone.R  # text, other.R\n└── sem-*.R\n```"),
                         ["R/gone.R"])

    def test_existing_files_and_other_things_pass(self):
        for text in (
            "`R/fit-glm.R`, `R/sem-*.R`, `R/`, `planning/TODOS.md:12`, [x](planning/TODOS.md#a)",
            "`planning/PLAN-<task>.md`, `planning/PLAN-YYYY-MM-DD.md`, `./R/fit-glm.R`, `~/projects/x/planning/gone.md`, [x](https://example.org/R/gone.R), [y](#here)",
            "`R/fit-glm.R --flag`, `docs/`, `scripts`, `R/fit-glm.R::te`, `planning/TODOS.md?plain=1`",
            "**Historical plan record:** `R/gone.R`",
        ):
            self.assertEqual(self.missing(text), [], text)


class Unrecorded(unittest.TestCase):
    def test_a_feature_or_fix_records_itself(self):
        log = ("\0fix: one (#1)\n\nR/a.R\n\0feat(sem)!: two (#2)\n\nR/a.R\n.STATUS\n\0docs: three (#3)\n\nREADME.md\n"
               "\0refactor: four (#4)\n\nNEWS.md\n\0perf: five (#5)\n\nR/b.R\n")
        self.assertEqual(planning.unrecorded(log), ["fix: one (#1)", "perf: five (#5)"])


class Main(unittest.TestCase):
    """The whole script in a small repository."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name) / "repo"
        self.root.mkdir()
        self.docs = {".STATUS": "# new\nx\n", "CLAUDE.md": "`R/a.R`\n", "AGENTS.md": "x\n", "R/a.R": "",
                     "planning/TODOS.md": "- [ ] x\n", "planning/README.md": "x\n",
                     "planning/medfit-roadmap.md": "## Current board\n\n### Now\nx\n", ".gitignore": "R/made/\n"}
        for name, text in self.docs.items():
            self.write(name, text)
        self.git("init", "-q")
        self.commit("feat: first é")
        self.write("R/a.R", "1")
        self.commit("fix: second (#635)")

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, name, text):
        (self.root / name).parent.mkdir(parents=True, exist_ok=True)
        (self.root / name).write_text(text, encoding="utf-8")

    def git(self, *args):
        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.org", "-c", "core.hooksPath=/dev/null",
                        "-c", "core.excludesFile=", "-c", "commit.gpgSign=false", *args], cwd=self.root, check=True, capture_output=True)

    def commit(self, subject):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", subject)

    def run_main(self, root=None):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = planning.main(root or self.root)
        return code, out.getvalue()

    def test_a_clean_tree_passes_with_a_note(self):
        self.write("CLAUDE.md", "`R/a.R` and `R/made/log.txt`\n")
        code, out = self.run_main()
        self.assertEqual(code, 0, out)
        self.assertIn("note: changed neither NEWS.md nor a status doc: fix: second (#635)", out)
        self.assertNotIn("feat: first é", out)

    def test_each_defect_fails(self):
        for name, text in (("CLAUDE.md", "#635 stays on hold.\n"), ("CLAUDE.md", "`R/gone.R`\n"),
                           (".STATUS", "# new\n#635 stays on hold.\n"), ("AGENTS.md", "[x](gone.md)\n")):
            self.write(name, text)
            code, out = self.run_main()
            self.assertEqual(code, 1, text)
            self.assertIn(f"FAIL  {name} ", out)
            self.write(name, self.docs[name])

    def test_a_merge_commit_counts(self):
        self.write(".STATUS", "# new\n#7 stays on hold.\n")
        self.assertEqual(self.run_main()[0], 0)
        self.commit("docs: hold")
        self.git("checkout", "-q", "-b", "side")
        self.write("R/a.R", "2")
        self.commit("fix: on the side (#8)")
        self.git("checkout", "-q", "-")
        self.git("merge", "-q", "--no-ff", "-m", "Merge pull request #7 from x/y", "side")
        self.assertEqual(self.run_main()[0], 1)

    def test_a_shallow_clone_says_so(self):
        self.write("CLAUDE.md", "#635 stays on hold.\n")
        self.commit("docs: third")
        self.assertEqual(self.run_main()[0], 1)  # the full clone fails
        self.git("clone", "-q", "--depth", "2", self.root.as_uri(), str(self.root.parent / "shallow"))
        code, out = self.run_main(self.root.parent / "shallow")
        self.assertEqual(code, 0, out)
        self.assertIn("shallow clone", out)


if __name__ == "__main__":
    unittest.main()
