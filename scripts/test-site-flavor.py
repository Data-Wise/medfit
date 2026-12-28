#!/usr/bin/env python3
"""Exercise the dev flavor rules, the release no-op and the fail-closed planted defects."""

import hashlib
import importlib.util
import re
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
        self.tracked = self.read("_pkgdown.yml")
        self.plain_config()

    def plain_config(self):
        """Write the tracked _pkgdown.yml without its includes block, so each test plants its own."""
        text, found = re.subn(r"^  includes:\n(?:    .*\n)+", "", self.tracked, flags=re.M)
        self.assertEqual(found, 1)
        (self.root / "_pkgdown.yml").write_text(text, encoding="utf-8")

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
        self.assertIn('version_tooltip: "Development version"', yml)  # pkgdown 2.2.1 ignores it; left alone
        self.assertEqual(yml.count("medfit-dev-banner"), 1)
        version = flavor.version_of(self.read("DESCRIPTION"))
        self.assertIn(f"development documentation ({version})", yml)
        self.assertIn('<a href="https://data-wise.github.io/medfit/">', yml)
        self.assertEqual(self.read("pkgdown/index.md").count('pak::pak("data-wise/medfit@dev")'), 1)
        self.assertNotIn('pak::pak("data-wise/medfit")', self.read("pkgdown/index.md"))
        qmd = self.read("vignettes/articles/guide-changes.qmd")
        self.assertNotIn(flavor.RELEASED, qmd)
        self.assertNotIn("/medfit/dev/", qmd)  # rendering would turn it into the missing ../medfit/dev/
        self.assertEqual(qmd, (REPO / "vignettes/articles/guide-changes.qmd").read_text(encoding="utf-8")
                         .replace(flavor.RELEASED, "../"))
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

    def read_yaml(self):
        """Parse _pkgdown.yml with PyYAML or R yaml; return a dict of the facts the tests need."""
        try:
            import yaml
        except ImportError:
            yaml = None
        if yaml is not None:
            config = yaml.safe_load(self.read("_pkgdown.yml"))
            includes = config["template"]["includes"]
            return {key: str(value) for key, value in includes.items()}
        if not shutil.which("Rscript"):
            self.skipTest("no YAML parser available")
        code = (
            'x <- yaml::read_yaml("_pkgdown.yml")$template$includes; '
            'for (n in names(x)) cat(n, ":", nchar(x[[n]]), ":", x[[n]], "\\n", sep = "")'
        )
        result = subprocess.run(["Rscript", "-e", code], cwd=self.root, capture_output=True, text=True)
        if "no package called" in result.stderr:
            self.skipTest("neither PyYAML nor R yaml is installed")
        self.assertEqual(result.returncode, 0, result.stderr)
        found = {}
        for line in result.stdout.splitlines():
            if ":" in line:
                key, _, rest = line.partition(":")
                found[key] = rest
        return found

    def add_includes(self, extra):
        self.edit("_pkgdown.yml", "  light-switch: true\n", "  light-switch: true\n  includes:\n" + extra)

    def test_banner_added_inside_existing_includes_block(self):
        self.add_includes("    before_navbar: |\n      <a class=\"medfit-switch\" href=\"/\">Release</a>\n")
        self.assertEqual(run("dev", self.root).returncode, 0)
        yml = self.read("_pkgdown.yml")
        self.assertEqual(yml.count("  includes:\n"), 1)
        found = self.read_yaml()
        self.assertIn("medfit-dev-banner", found["before_body"])
        self.assertIn("medfit-switch", found["before_navbar"])
        self.assertIn("Release", found["before_navbar"])

    def test_tracked_config_keeps_its_switch(self):
        (self.root / "_pkgdown.yml").write_text(self.tracked, encoding="utf-8")
        self.assertEqual(run("dev", self.root).returncode, 0)
        found = self.read_yaml()
        self.assertEqual(self.read("_pkgdown.yml").count("  includes:\n"), 1)
        self.assertIn("medfit-dev-banner", found["before_body"])
        self.assertIn("medfit-switch", found["before_navbar"])

    def test_banner_inside_includes_with_other_keys_after(self):
        self.add_includes("    in_header: |\n      <meta name=\"x\">\n    after_body: |\n      <p>tail</p>\n")
        self.assertEqual(run("dev", self.root).returncode, 0)
        found = self.read_yaml()
        self.assertEqual(sorted(found), ["after_body", "before_body", "in_header"])
        self.assertIn("medfit-dev-banner", found["before_body"])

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

    def test_planted_duplicate_before_body(self):
        self.add_includes("    before_body: |\n      <p>existing</p>\n")
        self.refused("already has before_body")

    def test_planted_two_includes_blocks(self):
        self.add_includes("    before_navbar: |\n      <p>a</p>\n")
        self.add_includes("    after_body: |\n      <p>b</p>\n")
        self.refused("at most 1 template includes key")

    def test_no_stray_files_after_a_run(self):
        before = sorted(p.relative_to(self.root).as_posix() for p in self.root.rglob("*") if p.is_file())
        self.assertEqual(run("dev", self.root).returncode, 0)
        after = sorted(p.relative_to(self.root).as_posix() for p in self.root.rglob("*") if p.is_file())
        self.assertEqual(before, after)

    def two_edits(self):
        return {self.root / "_pkgdown.yml": "partial one", self.root / "pkgdown/index.md": "partial two"}

    def leftovers(self):
        return [p.name for p in self.root.rglob(".*.tmp")]

    def test_planted_failure_while_staging_leaves_every_target_untouched(self):
        before = digests(self.root)
        original = flavor.tempfile.mkstemp
        calls = []

        def flaky(*args, **kwargs):
            calls.append(1)
            if len(calls) == 2:
                raise OSError("planted")
            return original(*args, **kwargs)

        flavor.tempfile.mkstemp = flaky
        try:
            with self.assertRaises(OSError):
                flavor.write_all(self.two_edits())
        finally:
            flavor.tempfile.mkstemp = original
        self.assertEqual(digests(self.root), before)
        self.assertEqual(self.leftovers(), [])

    def test_planted_failed_replace_removes_every_temp_file(self):
        before = digests(self.root)
        original = flavor.os.replace
        flavor.os.replace = lambda *_: (_ for _ in ()).throw(OSError("planted"))
        try:
            with self.assertRaises(OSError):
                flavor.write_all(self.two_edits())
        finally:
            flavor.os.replace = original
        self.assertEqual(digests(self.root), before)
        self.assertEqual(self.leftovers(), [])

    def test_main_reports_a_failed_replace_and_cleans_up(self):
        original = flavor.os.replace
        flavor.os.replace = lambda *_: (_ for _ in ()).throw(OSError("planted"))
        try:
            self.assertEqual(flavor.main(["site-flavor.py", "dev", str(self.root)]), 1)
        finally:
            flavor.os.replace = original
        self.assertEqual(self.leftovers(), [])

    def test_main_writes_every_file_through_os_replace(self):
        calls = []
        original = flavor.os.replace
        flavor.os.replace = lambda src, dst: (calls.append(Path(dst).name), original(src, dst))[1]
        try:
            self.assertEqual(flavor.main(["site-flavor.py", "dev", str(self.root)]), 0)
        finally:
            flavor.os.replace = original
        self.assertEqual(sorted(calls), ["_pkgdown.yml", "guide-changes.qmd", "index.md"])

    def test_includes_with_trailing_comment_gets_a_valid_banner(self):
        self.edit("_pkgdown.yml", "  light-switch: true\n",
                  "  light-switch: true\n  includes:  # site hooks\n    before_navbar: |\n      <p>nav</p>\n")
        self.assertEqual(run("dev", self.root).returncode, 0)
        yml = self.read("_pkgdown.yml")
        self.assertEqual(len(re.findall(r"^  includes", yml, re.M)), 1)
        found = self.read_yaml()
        self.assertIn("medfit-dev-banner", found["before_body"])
        self.assertIn("nav", found["before_navbar"])

    def test_planted_flow_form_includes_is_refused(self):
        self.edit("_pkgdown.yml", "  light-switch: true\n",
                  "  light-switch: true\n  includes: {before_navbar: '<p>nav</p>'}\n")
        self.refused("plain block")

    def test_planted_quoted_and_valued_includes_are_refused(self):
        for line in ('  "includes":\n    before_navbar: x\n', "  includes: null\n", "  includes : \n"):
            with self.subTest(line=line):
                self.setUp()
                self.edit("_pkgdown.yml", "  light-switch: true\n", "  light-switch: true\n" + line)
                self.refused("plain block")

    def test_crlf_files_stay_crlf(self):
        for f in FILES:
            data = (self.root / f).read_bytes().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            (self.root / f).write_bytes(data)
        self.assertEqual(run("dev", self.root).returncode, 0)
        for f in ("_pkgdown.yml", "pkgdown/index.md", "vignettes/articles/guide-changes.qmd"):
            data = (self.root / f).read_bytes()
            self.assertEqual(data.count(b"\n"), data.count(b"\r\n"), f)
        self.assertIn(b"  mode: devel\r\n", (self.root / "_pkgdown.yml").read_bytes())
        self.assertIn(b"medfit-dev-banner", (self.root / "_pkgdown.yml").read_bytes())
        self.assertIn("medfit-dev-banner", self.read_yaml()["before_body"])

    def test_mixed_line_endings_are_refused(self):
        self.edit("_pkgdown.yml", "  mode: auto\n", "  mode: auto\r\n")
        self.refused("mixed line endings")

    def test_version_is_html_escaped_in_the_banner(self):
        version = flavor.version_of(self.read("DESCRIPTION"))
        self.edit("DESCRIPTION", f"Version: {version}", f"Version: {version}<b>&")
        self.assertEqual(run("dev", self.root).returncode, 0)
        yml = self.read("_pkgdown.yml")
        self.assertIn(f"({version}&lt;b&gt;&amp;)", yml)
        self.assertNotIn("<b>", yml)

    def parse_text(self, text):
        """Parse YAML text with PyYAML or R yaml; return the template.includes mapping as strings."""
        (self.root / "_pkgdown.yml").write_text(text, encoding="utf-8")
        return self.read_yaml()

    def test_unterminated_last_line_anchor_gets_its_own_line(self):
        source = "template:\n  bootstrap: 5\n  light-switch: true"
        out = flavor.add_banner(source, "0.25.0")
        self.assertIn("  light-switch: true\n  includes:\n", out)
        self.assertIn("medfit-dev-banner", self.parse_text(out)["before_body"])

    def test_unterminated_last_line_includes_gets_its_own_line(self):
        source = "template:\n  bootstrap: 5\n  includes:"
        out = flavor.add_banner(source, "0.25.0")
        self.assertIn("  includes:\n    before_body: |\n", out)
        self.assertIn("medfit-dev-banner", self.parse_text(out)["before_body"])

    def test_unterminated_last_line_keeps_crlf(self):
        out = flavor.add_banner("template:\r\n  bootstrap: 5\r\n  light-switch: true", "0.25.0")
        self.assertIn("  light-switch: true\r\n  includes:\r\n", out)

    def test_unusual_unicode_line_breaks_inside_text_are_not_line_ends(self):
        source = ("template:\n  bootstrap: 5\n  # note\u2028with\x85odd\x0cbreaks\n  light-switch: true\n"
                  "  bslib:\n    primary: \"a\u2028b\"\nother: 1\n")
        out = flavor.add_banner(source, "0.25.0")
        self.assertEqual(out.count("  includes:\n"), 1)
        self.assertIn("# note\u2028with\x85odd\x0cbreaks\n", out)
        self.assertIn('primary: "a\u2028b"\nother: 1\n', out)
        self.assertEqual(out.replace(flavor.BODY.format(version="0.25.0"), "").replace("  includes:\n", ""), source)

    def test_planted_missing_version(self):
        self.edit("DESCRIPTION", "Version:", "Versions:")
        self.refused("Version line")


if __name__ == "__main__":
    unittest.main()
