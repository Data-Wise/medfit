#!/usr/bin/env python3
"""Turn a checkout into the development flavor of the website.

Usage: python3 scripts/site-flavor.py {release|dev} <repo-root>

release: a no-op. Exit 0 and write nothing.
dev: apply the rules below to the checkout at <repo-root>.

  1. _pkgdown.yml: "  mode: auto" (exactly 1) becomes "  mode: devel".
  2. _pkgdown.yml: a template.includes.before_body banner (class medfit-dev-banner) naming the
     Version from DESCRIPTION and linking the released site. Styles live in pkgdown/extra.scss.
     Without a template.includes block the script adds one; with exactly one plain block
     ("  includes:", optionally followed by a # comment) it adds before_body inside it (next to, for
     example, before_navbar). A second includes key, any other form of the key (flow form,
     quoted, with a value) and an existing before_body key are refused.
  3. pkgdown/index.md: pak::pak("data-wise/medfit") (exactly 1) becomes pak::pak("data-wise/medfit@dev").
  4. vignettes/articles/guide-changes.qmd: the absolute released-site links become links
     relative to articles/ (exactly LINK_COUNT). A /medfit/dev/ path does not work: rendering turns it
     into ../medfit/dev/, a missing page.

Fail closed: every rule must match its exact count, or the script prints the reason on stderr,
exits 1 and writes no file. All edits are computed in memory. Then every output is written to a
temporary file beside its target; any failure there removes the temporary files and leaves every
target untouched. Only after all temporary files exist does the script move them into place with
os.replace, one file at a time. Each replace is atomic, but the three are not one transaction: an
OS error between them (a permission change, say) would leave some files flavored. The script then
removes the unused temporary files, reports the error and exits 1; discard such a checkout and
start again from a fresh one (CI and local flavored copies are disposable).

Line endings are kept: files are read and written without newline translation, and a CRLF
_pkgdown.yml gets CRLF in the lines the script adds.

Second run: refused. A flavored tree carries the banner marker (or "mode: devel"), so the script
reports "already flavored" and writes nothing. Run it once on a fresh checkout.
"""

import html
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
    found = re.findall(r"^Version:[ \t]*(\S+)[ \t\r]*$", description, re.M)
    if len(found) != 1:
        raise Refused(f"DESCRIPTION: expected exactly 1 Version line, found {len(found)}")
    return found[0]


def terminated(line, eol):
    """Return the line with a line ending, so text inserted after the last line starts on its own line."""
    return line if line.endswith("\n") else line + eol


def add_banner(yml, version):
    """Add the before_body banner under template.includes, creating the block when absent."""
    eol = "\r\n" if "\r\n" in yml else "\n"
    # split on "\n" only: splitlines() also breaks at U+2028, \x85 and \x0c, which are legal inside YAML text
    lines = re.findall(r"[^\n]*\n|[^\n]+", yml)
    starts = [i for i, line in enumerate(lines) if line.rstrip(" \t\r\n") == "template:"]
    if len(starts) != 1:
        raise Refused(f"_pkgdown.yml: expected 1 template: block, found {len(starts)}")
    end = len(lines)
    for i in range(starts[0] + 1, len(lines)):
        # the block ends at the next top-level key; indented lines, comments and blanks belong to it
        if lines[i].strip() and not lines[i].startswith((" ", "#")):
            end = i
            break
    inside = range(starts[0] + 1, end)
    includes = [i for i in inside if re.match(r"  [\"']?includes[\"']?\s*:", lines[i])]
    body = BODY.format(version=html.escape(version)).replace("\n", eol)
    if len(includes) > 1:
        raise Refused(f"_pkgdown.yml: expected at most 1 template includes key, found {len(includes)}")
    if includes:
        if not re.fullmatch(r"  includes:[ \t]*(#.*)?", lines[includes[0]].rstrip("\r\n")):
            raise Refused("_pkgdown.yml: template.includes must be a plain block (other forms are refused)")
        stop = end
        for i in range(includes[0] + 1, end):
            if lines[i].strip() and not lines[i].startswith("    ") and not lines[i].lstrip().startswith("#"):
                stop = i
                break
        if any(re.match(r"    [\"']?before_body[\"']?\s*:", lines[i]) for i in range(includes[0] + 1, stop)):
            raise Refused("_pkgdown.yml: template.includes already has before_body")
        lines[includes[0]] = terminated(lines[includes[0]], eol)
        lines.insert(includes[0] + 1, body)
        return "".join(lines)
    anchors = [i for i in inside if lines[i].rstrip("\r\n") == INCLUDES_ANCHOR.rstrip("\n")]
    if len(anchors) != 1:
        raise Refused(f"_pkgdown.yml: expected 1 {INCLUDES_ANCHOR.strip()!r} anchor, found {len(anchors)}")
    lines[anchors[0]] = terminated(lines[anchors[0]], eol)
    lines.insert(anchors[0] + 1, "  includes:" + eol + body)
    return "".join(lines)


def write_all(edits):
    """Write every text to a temporary file first, then replace the targets; clean up on failure."""
    staged = []
    try:
        for path, text in edits.items():
            handle, name = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.", suffix=".tmp")
            staged.append((name, path))
            with os.fdopen(handle, "w", encoding="utf-8", newline="") as out:
                out.write(text)
            os.chmod(name, path.stat().st_mode & 0o7777)
        for name, path in staged:
            os.replace(name, path)
    except BaseException:
        for name, _ in staged:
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
            with open(path, encoding="utf-8", newline="") as handle:
                texts[path] = handle.read()
        except OSError as exc:
            raise Refused(f"cannot read {path}: {exc}")
    yml = texts[pkgdown]
    if MARKER in yml or re.search(r"^  mode: devel\r?$", yml, re.M):
        raise Refused("_pkgdown.yml is already flavored; run the dev flavor once on a fresh checkout")
    eol = "\r\n" if "\r\n" in yml else "\n"
    if eol == "\r\n" and yml.count("\n") != yml.count("\r\n"):
        raise Refused("_pkgdown.yml: mixed line endings")
    count(yml, MODE_OLD.replace("\n", eol), 1, "_pkgdown.yml")
    yml = yml.replace(MODE_OLD.replace("\n", eol), MODE_NEW.replace("\n", eol))
    yml = add_banner(yml, version_of(texts[root / "DESCRIPTION"]))
    md = texts[index]
    count(md, INSTALL_OLD, 1, "pkgdown/index.md")
    md = md.replace(INSTALL_OLD, INSTALL_NEW)
    qmd = texts[guide]
    count(qmd, RELEASED, LINK_COUNT, "vignettes/articles/guide-changes.qmd")
    qmd = qmd.replace(RELEASED, "../")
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
    try:
        write_all(edits)
    except OSError as exc:
        print(f"site-flavor: write failed: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
