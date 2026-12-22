#!/usr/bin/env python3
"""Exercise the dev flavor rules, the release no-op and the fail-closed planted defects."""

import hashlib
import importlib.util
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
SCRIPT = HERE / "site-flavor.py"
SPEC = importlib.util.spec_from_file_location("site_flavor", SCRIPT)
flavor = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(flavor)

FILES = ("_pkgdown.yml", "DESCRIPTION", "pkgdown/index.md", "vignettes/articles/guide-changes.qmd")


def run(mode, root):
    return subprocess.run([sys.executable, "-B", str(SCRIPT), mode, str(root)], capture_output=True, text=True)


def digests(root):
    return {f: hashlib.sha256((root / f).read_bytes()).hexdigest() for f in FILES}


class FlavorTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        for f in FILES:
            (self.root / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(REPO / f, self.root / f)

    def read(self, f):
        return (self.root / f).read_text(encoding="utf-8")

    def edit(self, f, old, new):
        text = self.read(f)
        self.assertIn(old, text)
        (self.root / f).write_text(text.replace(old, new), encoding="utf-8")

    def refused(self, fragment):
        before = digests(self.root)
        result = run("dev", self.root)
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn(fragment, result.stderr)
        self.assertEqual(digests(self.root), before)

    def test_each_rule_applied_once(self):
        result = run("dev", self.root)
        self.assertEqual(result.returncode, 0, result.stderr)
        yml = self.read("_pkgdown.yml")
        self.assertEqual(yml.count("  mode: devel\n"), 1)
        self.assertNotIn("  mode: auto", yml)
        self.assertIn("unreleased changes on the dev branch", yml)
        self.assertNotIn('version_tooltip: "Development version"', yml)
        self.assertEqual(yml.count("medfit-dev-banner"), 1)
        version = flavor.version_of(self.read("DESCRIPTION"))
        self.assertIn(f"development documentation ({version})", yml)
        self.assertIn('<a href="https://data-wise.github.io/medfit/">', yml)
        self.assertEqual(self.read("pkgdown/index.md").count('pak::pak("data-wise/medfit@dev")'), 1)
        self.assertNotIn('pak::pak("data-wise/medfit")', self.read("pkgdown/index.md"))
        qmd = self.read("vignettes/articles/guide-changes.qmd")
        self.assertNotIn(flavor.RELEASED, qmd)
        self.assertEqual(qmd.count("/medfit/dev/"), flavor.LINK_COUNT)
        self.assertEqual(self.read("DESCRIPTION"), (REPO / "DESCRIPTION").read_text(encoding="utf-8"))

    def test_yaml_stays_valid(self):
        self.assertEqual(run("dev", self.root).returncode, 0)
        try:
            import yaml
        except ImportError:
            yaml = None
        if yaml is not None:
            config = yaml.safe_load(self.read("_pkgdown.yml"))
            self.assertEqual(config["development"]["mode"], "devel")
            self.assertIn("medfit-dev-banner", config["template"]["includes"]["before_body"])
            self.assertEqual(config["template"]["bootstrap"], 5)
        elif shutil.which("Rscript"):
            code = (
                'x <- yaml::read_yaml("_pkgdown.yml"); stopifnot(identical(x$development$mode, "devel"), '
                'grepl("medfit-dev-banner", x$template$includes$before_body), x$template$bootstrap == 5)'
            )
            result = subprocess.run(["Rscript", "-e", code], cwd=self.root, capture_output=True, text=True)
            if "no package called" in result.stderr:
                self.skipTest("neither PyYAML nor R yaml is installed")
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.skipTest("no YAML parser available")

    def test_release_writes_nothing(self):
        before = digests(self.root)
        result = run("release", self.root)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stderr, "")
        self.assertEqual(digests(self.root), before)

    def test_second_run_is_refused_and_writes_nothing(self):
        self.assertEqual(run("dev", self.root).returncode, 0)
        self.refused("already flavored")

    def test_bad_usage(self):
        self.assertEqual(run("staging", self.root).returncode, 2)

    def test_planted_drifted_install_line(self):
        self.edit("pkgdown/index.md", 'pak::pak("data-wise/medfit")', 'pak::pak("data-wise/medfit", ask = FALSE)')
        self.refused("pkgdown/index.md")

    def test_planted_duplicated_install_line(self):
        self.edit("pkgdown/index.md", 'pak::pak("data-wise/medfit")', 'pak::pak("data-wise/medfit") and pak::pak("data-wise/medfit")')
        self.refused("expected 1 match(es)")

    def test_planted_duplicated_mode_line(self):
        self.edit("_pkgdown.yml", "  mode: auto\n", "  mode: auto\n  mode: auto\n")
        self.refused("found 2")

    def test_planted_missing_mode_line(self):
        self.edit("_pkgdown.yml", "  mode: auto\n", "")
        self.refused("found 0")

    def test_planted_link_count_drift(self):
        self.edit("vignettes/articles/guide-changes.qmd", "https://data-wise.github.io/medfit/#install",
                  "https://data-wise.github.io/medfit/#install and https://data-wise.github.io/medfit/")
        self.refused("guide-changes.qmd")

    def test_planted_missing_tooltip(self):
        self.edit("_pkgdown.yml", 'version_tooltip: "Development version"', 'version_tooltip: "Dev"')
        self.refused("version_tooltip")

    def test_planted_missing_version(self):
        self.edit("DESCRIPTION", "Version:", "Versions:")
        self.refused("Version line")


if __name__ == "__main__":
    unittest.main()
