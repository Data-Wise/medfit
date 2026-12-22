#!/usr/bin/env python3
"""Turn a checkout into the development flavor of the website.

Usage: python3 scripts/site-flavor.py {release|dev} <repo-root>

release: a no-op. Exit 0 and write nothing.
dev: apply the rules below to the checkout at <repo-root>.

  1. _pkgdown.yml: "  mode: auto" (exactly 1) becomes "  mode: devel".
  2. _pkgdown.yml: the version_tooltip line (exactly 1) says these are unreleased changes.
  3. _pkgdown.yml: a template.includes.before_body banner (class medfit-dev-banner) naming the
     Version from DESCRIPTION and linking the released site. Styles live in pkgdown/extra.scss.
  4. pkgdown/index.md: pak::pak("data-wise/medfit") (exactly 1) becomes pak::pak("data-wise/medfit@dev").
  5. vignettes/articles/guide-changes.qmd: the absolute released-site links become /medfit/dev/
     links (exactly LINK_COUNT).

Fail closed: every rule must match its exact count, or the script prints the reason on stderr,
exits 1 and writes no file. All edits are computed in memory, then written together.

Second run: refused. A flavored tree carries the banner marker (or "mode: devel"), so the script
reports "already flavored" and writes nothing. Run it once on a fresh checkout.
"""

import re
import sys
from pathlib import Path

LINK_COUNT = 2  # absolute released-site links in vignettes/articles/guide-changes.qmd
RELEASED = "https://data-wise.github.io/medfit/"
MARKER = "medfit-dev-banner"
MODE_OLD = "  mode: auto\n"
MODE_NEW = "  mode: devel\n"
TOOLTIP_RE = re.compile(r'^  version_tooltip: "Development version"\n', re.M)
TOOLTIP_NEW = '  version_tooltip: "Development version: unreleased changes on the dev branch"\n'
INCLUDES_ANCHOR = "  light-switch: true\n"
INSTALL_OLD = 'pak::pak("data-wise/medfit")'
INSTALL_NEW = 'pak::pak("data-wise/medfit@dev")'
BANNER = (
    "  includes:\n"
    "    before_body: |\n"
    '      <div class="medfit-dev-banner">You are reading the development documentation ({version}). '
    'The released version is at <a href="' + RELEASED + '">data-wise.github.io/medfit</a>.</div>\n'
)


class Refused(Exception):
    pass


def count(text, needle, expected, where):
    found = text.count(needle)
    if found != expected:
        raise Refused(f"{where}: expected {expected} match(es) of {needle.strip()!r}, found {found}")


def version_of(description):
    found = re.findall(r"^Version:[ \t]*(\S+)[ \t]*$", description, re.M)
    if len(found) != 1:
        raise Refused(f"DESCRIPTION: expected exactly 1 Version line, found {len(found)}")
    return found[0]


def flavor_dev(root):
    """Return {path: new text} for every rule, or raise Refused."""
    pkgdown = root / "_pkgdown.yml"
    index = root / "pkgdown" / "index.md"
    guide = root / "vignettes" / "articles" / "guide-changes.qmd"
    texts = {}
    for path in (pkgdown, index, guide, root / "DESCRIPTION"):
        try:
            texts[path] = path.read_text(encoding="utf-8")
        except OSError as exc:
            raise Refused(f"cannot read {path}: {exc}")
    yml = texts[pkgdown]
    if MARKER in yml or "  mode: devel\n" in yml:
        raise Refused("_pkgdown.yml is already flavored; run the dev flavor once on a fresh checkout")
    count(yml, MODE_OLD, 1, "_pkgdown.yml")
    yml = yml.replace(MODE_OLD, MODE_NEW)
    if len(TOOLTIP_RE.findall(yml)) != 1:
        raise Refused('_pkgdown.yml: expected 1 line version_tooltip: "Development version"')
    yml = TOOLTIP_RE.sub(lambda _: TOOLTIP_NEW, yml)
    count(yml, "template:\n", 1, "_pkgdown.yml")
    count(yml, INCLUDES_ANCHOR, 1, "_pkgdown.yml")
    if re.search(r"^  includes:", yml, re.M):
        raise Refused("_pkgdown.yml: template.includes already exists; extend the rule before flavoring")
    banner = BANNER.format(version=version_of(texts[root / "DESCRIPTION"]))
    yml = yml.replace(INCLUDES_ANCHOR, INCLUDES_ANCHOR + banner)
    md = texts[index]
    count(md, INSTALL_OLD, 1, "pkgdown/index.md")
    md = md.replace(INSTALL_OLD, INSTALL_NEW)
    qmd = texts[guide]
    count(qmd, RELEASED, LINK_COUNT, "vignettes/articles/guide-changes.qmd")
    qmd = qmd.replace(RELEASED, "/medfit/dev/")
    return {pkgdown: yml, index: md, guide: qmd}


def main(argv):
    if len(argv) != 3 or argv[1] not in ("release", "dev"):
        print("usage: site-flavor.py {release|dev} <repo-root>", file=sys.stderr)
        return 2
    if argv[1] == "release":
        return 0
    root = Path(argv[2])
    if not root.is_dir():
        print(f"site-flavor: {root} is not a directory", file=sys.stderr)
        return 2
    try:
        edits = flavor_dev(root)
    except Refused as exc:
        print(f"site-flavor: {exc}", file=sys.stderr)
        return 1
    for path, text in edits.items():
        path.write_text(text, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
