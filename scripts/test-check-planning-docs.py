"""Fixtures for scripts/check-planning-docs.py: each rule catches a planted defect and leaves correct text alone."""

import importlib.util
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
        ):
            self.assertEqual(self.stale(text), ["635"], text)

    def test_correct_text_passes(self):
        for text in (
            "CRAN and PR #635 stay on hold.".replace("635", "999"),  # not merged
            "#635 merged. CRAN stays on hold.",
            "#635 is no longer on hold.",
            "CRAN is on hold; #635 shipped.",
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
        for name in ("R/fit-glm.R", "R/sem-ml.R", "planning/TODOS.md", "planning/specs/A.md", "tests/testthat/test-a.R"):
            (self.root / name).parent.mkdir(parents=True, exist_ok=True)
            (self.root / name).write_text("")

    def tearDown(self):
        self.tmp.cleanup()

    def missing(self, text, name="CLAUDE.md"):
        return planning.missing_paths(text, name, self.root)

    def test_missing_files_are_found(self):
        self.assertEqual(self.missing("see `R/gone.R` and `planning/PLAN-gone-*.md`"), ["R/gone.R", "planning/PLAN-gone-*.md"])
        self.assertEqual(self.missing("[x](planning/gone.md#part)"), ["planning/gone.md"])
        self.assertEqual(self.missing("[x](gone.md) and [y](specs/A.md)", "planning/README.md"), ["planning/gone.md"])
        self.assertEqual(self.missing("```\nR/\n├── fit-glm.R, gone.R  # text, other.R\n└── sem-*.R\n```"), ["R/gone.R"])

    def test_existing_files_and_other_things_pass(self):
        for text in (
            "`R/fit-glm.R`, `R/sem-*.R`, `R/`, `planning/TODOS.md:12`, [x](planning/TODOS.md#a)",
            "`planning/PLAN-<task>.md`, `~/projects/x/planning/gone.md`, [x](https://example.org/R/gone.R), [y](#here)",
            "`R/fit-glm.R --flag`, `docs/`, `scripts`",
        ):
            self.assertEqual(self.missing(text), [], text)


class Mentions(unittest.TestCase):
    def test_features_and_fixes_need_a_mention(self):
        log = ["fix: one (#1)", "feat(sem)!: two (#2)", "docs: three (#3)", "refactor: four (#4)", "fix: no number"]
        self.assertEqual(planning.unmentioned(log, "text #1, [#12] and #4"), ["feat(sem)!: two (#2)"])


if __name__ == "__main__":
    unittest.main()
