#!/usr/bin/env python3
"""Turn a checkout into the development flavor of the website.

Usage: python3 scripts/site-flavor.py {release|dev} <repo-root>

release: a no-op. Exit 0 and write nothing.
dev: apply the rules below to the checkout at <repo-root>.

  1. _pkgdown.yml: "  mode: auto" (exactly 1) becomes "  mode: devel".
  2. _pkgdown.yml: a template.includes.before_body banner (class medfit-dev-banner) naming the
     Version from DESCRIPTION and linking the released site. Styles live in pkgdown/extra.scss.
     Without a template.includes block the script adds one; with exactly one it adds before_body
     inside it (next to, for example, before_navbar); a second includes block or an existing
     before_body key is refused.
  3. pkgdown/index.md: pak::pak("data-wise/medfit") (exactly 1) becomes pak::pak("data-wise/medfit@dev").
  4. vignettes/articles/guide-changes.qmd: the absolute released-site links become /medfit/dev/
     links (exactly LINK_COUNT).

Fail closed: every rule must match its exact count, or the script prints the reason on stderr,
exits 1 and writes no file. All edits are computed in memory, then each file is written to a temporary file in its directory and moved
into place with os.replace.

Second run: refused. A flavored tree carries the banner marker (or "mode: devel"), so the script
reports "already flavored" and writes nothing. Run it once on a fresh checkout.
"""

import os
import re
import sys
import tempfile
from pathlib import Path

LINK_COUNT = 2  # absolute released-site links in vignettes/articles/guide-changes.qmd
RELEASED = "https://data-wise.github.io/medfit/"
MARKER = "medfit-dev-banner"
MODE_OLD = "  mode: auto\n"
MODE_NEW = "  mode: devel\n"
INCLUDES_ANCHOR = "  light-switch: true\n"
INSTALL_OLD = 'pak::pak("data-wise/medfit")'
INSTALL_NEW = 'pak::pak("data-wise/medfit@dev")'
BODY = (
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


def add_banner(yml, version):
    """Add the before_body banner under template.includes, creating the block when absent."""
    lines = yml.splitlines(keepends=True)
    starts = [i for i, line in enumerate(lines) if line.rstrip() == "template:"]
    if len(starts) != 1:
        raise Refused(f"_pkgdown.yml: expected 1 template: block, found {len(starts)}")
    end = len(lines)
    for i in range(starts[0] + 1, len(lines)):
        # the block ends at the next top-level key; indented lines, comments and blanks belong to it
        if lines[i].strip() and not lines[i].startswith((" ", "#")):
            end = i
            break
    inside = range(starts[0] + 1, end)
    includes = [i for i in inside if re.match(r"  includes:[ \t]*$", lines[i])]
    body = BODY.format(version=version)
    if len(includes) > 1:
        raise Refused(f"_pkgdown.yml: expected at most 1 template includes block, found {len(includes)}")
    if includes:
        stop = end
        for i in range(includes[0] + 1, end):
            if lines[i].strip() and not lines[i].startswith("    ") and not lines[i].lstrip().startswith("#"):
                stop = i
                break
        if any(re.match(r"    before_body:", lines[i]) for i in range(includes[0] + 1, stop)):
            raise Refused("_pkgdown.yml: template.includes already has before_body")
        lines.insert(includes[0] + 1, body)
        return "".join(lines)
    anchors = [i for i in inside if lines[i] == INCLUDES_ANCHOR]
    if len(anchors) != 1:
        raise Refused(f"_pkgdown.yml: expected 1 {INCLUDES_ANCHOR.strip()!r} anchor, found {len(anchors)}")
    lines.insert(anchors[0] + 1, "  includes:\n" + body)
    return "".join(lines)


def write_atomic(path, text):
    handle, name = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.", suffix=".tmp")
    try:
        with os.fdopen(handle, "w", encoding="utf-8", newline="") as out:
            out.write(text)
        os.chmod(name, path.stat().st_mode & 0o7777)
        os.replace(name, path)
    except BaseException:
        if os.path.exists(name):
            os.unlink(name)
        raise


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
    yml = add_banner(yml, version_of(texts[root / "DESCRIPTION"]))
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
        write_atomic(path, text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
