#!/usr/bin/env python3
"""Check that CLAUDE.md, AGENTS.md, .STATUS and the planning docs agree with the repository.

Fails when
  * current text calls a pull request "on hold" or "shelved" that git shows as merged; or
  * CLAUDE.md, AGENTS.md or planning/README.md names a file of this repository that does not exist.
Prints a note, without failing, for a feature, fix or refactoring among the last 40 merges that neither NEWS.md nor
the status docs mention.

Current text is the newest entry and the `next:` field of .STATUS, the open items of planning/TODOS.md, the first
section of the roadmap's current board, and CLAUDE.md without its paragraphs marked Historical. Older entries were
right when they were written and are not read. Whether the wording is right is for the author and the reviewer.

Usage: python3 scripts/check-planning-docs.py
Exit:  0 when nothing fails; 1 otherwise.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STATUS_DOCS = (".STATUS", "CLAUDE.md", "planning/TODOS.md", "planning/medfit-roadmap.md")
PATH_DOCS = ("CLAUDE.md", "AGENTS.md", "planning/README.md")
TOP = r"(?:R|tests|scripts|planning|vignettes|inst|man|\.claude|\.agents|\.github)/"
HOLD = re.compile(
    r"(?<![\w/])#(\d+)\b(?:(?!no longer)[^.;#]){0,60}?\b(?:on hold|shelved)"
    r"|\bon hold:[^.;]{0,80}?(?<![\w/])#(\d+)\b", re.IGNORECASE)


def current(name, text):
    """The part of a status doc that claims to describe the present."""
    if name == ".STATUS":
        entries = re.split(r"^# ", text, flags=re.MULTILINE)
        return "\n\n".join(entries[:2] + re.findall(r"^next:.*$", text, re.MULTILINE))
    if name == "planning/TODOS.md":
        return "\n\n".join(re.findall(r"^- \[ \].*(?:\n[ \t]+\S.*)*", text, re.MULTILINE))
    if name == "planning/medfit-roadmap.md":
        parts = re.split(r"^## Current board$", text, flags=re.MULTILINE)
        if len(parts) != 2:
            raise ValueError(f"{name}: expected one '## Current board' heading")
        return "\n### ".join(re.split(r"^### ", parts[1], flags=re.MULTILINE)[:2])
    return "\n\n".join(p for p in re.split(r"\n\s*\n", text) if not p.startswith("**Historical"))


def stale_holds(text, merged):
    """(number, passage) for each merged pull request that the text calls on hold."""
    text = re.sub(r"\[([^\]]*#\d+)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"(?<!\n)\n(?!\n)\s*", " ", text)
    hits = ((m.group(1) or m.group(2), " ".join(m.group(0).split())) for m in HOLD.finditer(text))
    return [(n, passage) for n, passage in hits if n in merged]


def missing_paths(text, name, root):
    """Files named in backticks, in links or in a file tree that the repository does not have."""
    named = re.findall(rf"`({TOP}[^`\s]*)`", text)
    here = Path(name).parent
    for target in re.findall(r"\]\(([^)\s]+)\)", text):
        if not re.match(r"[a-z]+:|#", target):
            named.append(str(here / target))
    folder = None
    for line in text.splitlines():
        if re.fullmatch(rf"{TOP}(?:\S*/)?", line):
            folder = line
        elif folder and re.match(r"[├└]── ", line):
            named += [folder + f for f in re.findall(r"[\w.*-]+\.\w+", line[4:].split("#")[0])]
        elif not line.startswith(("│", " ")):
            folder = None
    out = []
    for path in named:
        path = re.sub(r"(?:#.*|:\d+(?:-\d+)?)$", "", path)
        if re.search(r"[<>{}]|\.\.\.|…", path) or path in out:
            continue
        if not (any(root.glob(path)) if "*" in path else (root / path).exists()):
            out.append(path)
    return out


def unmentioned(subjects, text):
    """Merged features, fixes and refactorings whose number the text does not contain."""
    out = []
    for s in subjects:
        m = re.match(r"(?:feat|fix|refactor|perf)(?:\([^)]*\))?!?: .*\(#(\d+)\)$", s)
        if m and not re.search(rf"#{m.group(1)}\b", text):
            out.append(s)
    return out


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout


def ignored(path):
    """Is this a file that git ignores, such as the output of a tool?"""
    return subprocess.run(["git", "check-ignore", "-q", path], cwd=ROOT).returncode == 0


def main():
    docs = {name: (ROOT / name).read_text() for name in {*STATUS_DOCS, *PATH_DOCS, "NEWS.md"}}
    failures = []
    for name in PATH_DOCS:
        failures += [f"{name} names {p}, which does not exist" for p in missing_paths(docs[name], name, ROOT)
                     if not ignored(p)]
    if git("rev-parse", "--is-shallow-repository").strip() == "true":
        print("note: shallow clone, so merged pull requests were not compared")
    else:
        merged = set(re.findall(r"\(#(\d+)\)$|^Merge pull request #(\d+)", git("log", "--format=%s"), re.MULTILINE))
        merged = {n for pair in merged for n in pair if n}
        for name in STATUS_DOCS:
            for n, passage in stale_holds(current(name, docs[name]), merged):
                failures.append(f'{name} calls #{n} on hold, but it is merged: "{passage}"')
        recent = git("log", "--first-parent", "-40", "--format=%s").splitlines()
        for s in unmentioned(recent, "\n".join(docs[n] for n in (*STATUS_DOCS, "NEWS.md"))):
            print(f"note: not mentioned in NEWS.md or the status docs: {s}")
    for f in failures:
        print(f"FAIL  {f}")
    if not failures:
        print("planning docs: PASS")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
