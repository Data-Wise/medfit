#!/usr/bin/env python3
"""Check that CLAUDE.md, AGENTS.md, .STATUS and the planning docs agree with the repository.

Fails when
  * current text calls a pull request on hold, held, shelved or parked that git shows as merged; or
  * CLAUDE.md, AGENTS.md or planning/README.md names a file of this repository that does not exist.
Prints a note, without failing, for a feature, fix or refactoring among the last 20 merges that changed neither NEWS.md
nor a status doc.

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
HOLD = re.compile(r"\b(?:on hold|held|shelved|parked)\b", re.IGNORECASE)
# A sentence with one of these reports a change, or is about something else that is on hold
OTHER = re.compile(r"\b(?:merged|shipped|released|no longer|not|until|was|were|while|see)\b", re.IGNORECASE)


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
    return without_history(text)


def without_history(text):
    return "\n\n".join(p for p in re.split(r"\n\s*\n", text) if not p.startswith("**Historical"))


def stale_holds(text, merged):
    """(number, sentence) for each merged pull request that the text calls on hold."""
    text = re.sub(r"\[([^\]]*#\d+)\]\([^)]*\)", r"\1", text)
    out = []
    for block in re.split(r"\n\s*\n|\n(?=[-|#]|\d+\. )", text):
        for sentence in re.split(r"(?<=[.;])\s+", " ".join(block.split())):
            if OTHER.search(sentence):
                continue
            holds = [m.start() for m in HOLD.finditer(sentence)]
            for m in re.finditer(r"(?<![\w/])#(\d+)\b", sentence):
                # a long sentence can hold one thing and list others
                if m.group(1) in merged and any(abs(m.start() - h) <= 60 for h in holds):
                    out.append((m.group(1), sentence))
    return out


def missing_paths(text, name, root):
    """Files named in backticks, in links or in a file tree that the repository does not have."""
    text = without_history(text)
    named = [t for span in re.findall(r"`([^`\n]+)`", text) for t in span.split() if re.match(TOP, t)]
    here = Path(name).parent
    for target in re.findall(r"\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)", text):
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
        path = re.sub(r"(?:[#?].*|::.*|:\d+(?:-\d+)?|[,;:.)]+)$", "", path)
        if re.search(r"[<>{}$|]|\.\.\.|…", path) or path in out:
            continue
        if not (any(root.glob(path)) if "*" in path else (root / path).exists()):
            out.append(path)
    return out


def unrecorded(log):
    """Merged features, fixes and refactorings that changed neither NEWS.md nor a status doc.

    `log` is `git log --format=%x00%s --name-only`.
    """
    out = []
    for entry in log.split("\0")[1:]:
        subject, *files = [x for x in entry.splitlines() if x]
        kind = re.match(r"(?:feat|fix|refactor|perf)(?:\([^)]*\))?!?: .*\(#\d+\)$", subject)
        if kind and not {*STATUS_DOCS, "NEWS.md"} & {*files}:
            out.append(subject)
    return out


def git(root, *args):
    return subprocess.run(["git", *args], cwd=root, capture_output=True, text=True, check=True).stdout


def ignored(root, path):
    """Is this a file that the repository's .gitignore lists, such as the output of a tool?"""
    return subprocess.run(["git", "-c", "core.excludesFile=", "check-ignore", "-q", path], cwd=root).returncode == 0


def main(root=ROOT):
    docs = {name: (root / name).read_text(encoding="utf-8") for name in {*STATUS_DOCS, *PATH_DOCS}}
    failures = []
    for name in PATH_DOCS:
        failures += [f"{name} names {p}, which does not exist (for a file of another repository write its name first; "
                     "for a removed one leave out the backticks)"
                     for p in missing_paths(docs[name], name, root) if not ignored(root, p)]
    if git(root, "rev-parse", "--is-shallow-repository").strip() == "true":
        print("note: shallow clone, so merged pull requests were not compared")
    else:
        subjects = git(root, "log", "--format=%s")
        merged = set(re.findall(r"\(#(\d+)\)$", subjects, re.MULTILINE))
        merged |= set(re.findall(r"^Merge pull request #(\d+)", subjects, re.MULTILINE))
        for name in STATUS_DOCS:
            for n, sentence in stale_holds(current(name, docs[name]), merged):
                failures.append(f'{name} calls #{n} on hold, but it is merged: "{sentence[:160]}"')
        for s in unrecorded(git(root, "log", "--first-parent", "-m", "-20", "--format=%x00%s", "--name-only")):
            print(f"note: changed neither NEWS.md nor a status doc: {s}")
    for f in failures:
        print(f"FAIL  {f}")
    if not failures:
        print("planning docs: PASS")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
