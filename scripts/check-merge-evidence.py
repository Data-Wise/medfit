#!/usr/bin/env python3
"""Run dev gates with a task-local, docs-only post-squash shortcut."""

import argparse
import json
import os
import re
import stat
import subprocess
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

import integration_guard as guard
from merge_environment import FIELDS, capture, git

DOCS = {b".STATUS", b"planning/medfit-roadmap.md"}
MAX_AGE = timedelta(hours=2)
ARTIFACTS = (
    "rforge.log",
    "rforge-source.log",
    "r-cmd-check.log",
    "serial.log",
    "source-run.log",
)
ERRORS = (KeyError, OSError, TypeError, ValueError, subprocess.SubprocessError)


def oid(value):
    if not re.fullmatch(r"[0-9a-f]{40}", value):
        raise argparse.ArgumentTypeError("provide full Git object IDs")
    return value


def identity(root):
    return git(root, "rev-parse", "HEAD", "HEAD^{tree}").decode().splitlines()


def docs_only(root, base, head):
    raw = git(
        root,
        "diff",
        "--raw",
        "--no-renames",
        "--ignore-submodules=none",
        "-z",
        base,
        head,
        "--",
    )
    changes = raw.split(b"\0")[:-1]
    return (
        bool(changes)
        and len(changes) % 2 == 0
        and all(
            name in DOCS
            and info.startswith(b":100644 100644 ")
            and info.endswith(b" M")
            for info, name in zip(changes[::2], changes[1::2])
        )
    )


def snapshot(root):
    try:
        value = capture(root)
        if value["rforge_dirty"] or value["unknowns"]:
            print(
                "Environment incomplete or Rforge source dirty. Full checks required."
            )
            return None
        return value
    except ERRORS as exc:
        print(
            f"Environment capture unavailable ({type(exc).__name__}). Full checks required."
        )
        return None


def compatible(*values):
    if any(value is None for value in values):
        return False
    env = values[0]["environment"]
    return (
        set(env) == set(FIELDS)
        and all(
            isinstance(h, str) and re.fullmatch(r"[0-9a-f]{64}", h)
            for h in env.values()
        )
        and all(
            value["clean"] is True
            and value["rforge_dirty"] is False
            and value["unknowns"] == []
            and value["environment"] == env
            for value in values
        )
    )


def secure_file(path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
        raise ValueError("invalid evidence file")
    return path


def hashes(directory):
    return {
        name: sha256(secure_file(directory / name).read_bytes()).hexdigest()
        for name in ARTIFACTS
    }


def fresh_directory(path):
    if path.exists() or path.is_symlink():
        raise ValueError("evidence directory already exists")
    path.mkdir(mode=0o700)


def private_directory(path):
    info = path.lstat()
    return (
        stat.S_ISDIR(info.st_mode)
        and info.st_uid == os.getuid()
        and not info.st_mode & 0o077
    )


def full_checks(root, evidence=None):
    commands = (
        ("rforge.log", ["python3.12", "-B", "scripts/check-dev.py"]),
        ("serial.log", ["sh", "scripts/check-local.sh", "--full-tests"]),
    )

    def run(name, args):
        if evidence is None:
            subprocess.run(args, cwd=root, check=True)
            return
        print(f"Running {name}: {evidence / name}", flush=True)
        with (evidence / name).open("x") as log:
            subprocess.run(
                args, cwd=root, check=True, stdout=log, stderr=subprocess.STDOUT
            )

    with ThreadPoolExecutor(max_workers=len(commands)) as pool:
        pending = [pool.submit(run, *command) for command in commands]
        for job in pending:
            job.result()
    if evidence is None:
        return
    for output, artifact, pattern, relative in (
        ("rforge.log", "rforge-source.log", r"^evidence dir: (.+)$", "source.log"),
        ("rforge.log", "r-cmd-check.log", r"^\s+check log: (.+)$", None),
        ("serial.log", "source-run.log", r"^check-local: .* log: (.+)$", None),
    ):
        match = re.search(pattern, (evidence / output).read_text(), re.MULTILINE)
        if match:
            source = Path(match[1])
            if relative:
                source /= relative
            if source.is_file():
                (evidence / artifact).write_bytes(source.read_bytes())


def verified_logs(directory, head, tree):
    source = secure_file(directory / "source-run.log").read_text()
    rforge = secure_file(directory / "rforge.log").read_text()
    package = secure_file(directory / "r-cmd-check.log").read_text()
    rforge_source = secure_file(directory / "rforge-source.log").read_text()
    return (
        rforge_source.rsplit("--stdout--\n", 1)[-1].splitlines()[:2] == [head, tree]
        and re.search(r"^check-dev: PASS;", rforge, re.MULTILINE)
        and re.search(r"^Status: OK$", package, re.MULTILINE)
        and re.search(
            rf"^source_end commit={head} tree={tree} source_state=clean source_eligible=yes$",
            source,
            re.MULTILINE,
        )
        and "test_timing mode=parallel_requested" not in source
        and re.search(r"^run finish .* status=passed exit=0$", source, re.MULTILINE)
        and re.search(
            r"^test_totals files=[1-9]\d* blocks=[1-9]\d* passed=[1-9]\d* failed=0 errors=0 warnings=0 skipped=\d+$",
            source,
            re.MULTILINE,
        )
    )


def pre(root, base, directory):
    head, tree = identity(root)
    if (
        not docs_only(root, base, head)
        or git(root, "merge-base", base, head).decode().strip() != base
    ):
        full_checks(root)
        return
    fresh_directory(directory)
    before = snapshot(root)
    full_checks(root, directory)
    after = snapshot(root)
    if not all((directory / name).is_file() for name in ARTIFACTS):
        print("Full gates passed. One or more evidence artifacts are missing.")
        return
    if (
        not compatible(before, after)
        or (after["head"], after["tree"]) != (head, tree)
        or not verified_logs(directory, head, tree)
    ):
        print("Full gates passed. No reusable evidence.")
        return
    receipt = {
        "version": 1,
        "base": base,
        "head": head,
        "tree": tree,
        "before": before,
        "after": after,
        "artifacts": hashes(directory),
    }
    with (directory / "receipt.json").open("x") as handle:
        json.dump(receipt, handle, sort_keys=True)
    print(f"Full gates passed. Evidence saved in {directory}.")


def reusable(receipt, args, landed, current, now):
    if current is None or (current["head"], current["tree"]) != (landed, args.tree):
        return False
    if (receipt["version"], receipt["head"], receipt["base"], receipt["tree"]) != (
        1,
        args.head,
        args.base,
        args.tree,
    ):
        return False
    before, after = receipt["before"], receipt["after"]
    if any(
        (row["head"], row["tree"]) != (args.head, args.tree) for row in (before, after)
    ):
        return False
    start, end, post = (
        datetime.fromisoformat(row["captured_at"]) for row in (before, after, current)
    )
    return (
        start <= end <= post <= now
        and now - start <= MAX_AGE
        and compatible(before, after, current)
    )


def check_docs(root):
    with TemporaryDirectory(prefix="medfit-post-docs-") as lib:
        subprocess.run(
            ["R", "CMD", "INSTALL", f"--library={lib}", "."], cwd=root, check=True
        )
        code = """
args <- commandArgs(TRUE)
library(medfit, lib.loc = args[[1L]])
stopifnot(dirname(normalizePath(find.package("medfit"))) == normalizePath(args[[1L]]))
stopifnot(as.character(packageVersion("medfit")) == read.dcf("DESCRIPTION", fields = "Version")[[1L]])
Sys.setenv(NOT_CRAN = "true")
result <- as.data.frame(testthat::test_file("tests/testthat/test-docs-release.R", reporter = "summary"))
stopifnot(sum(result$passed) > 0, !any(result$failed | result$error | result$warning | result$skipped))
"""
        subprocess.run(["Rscript", "--vanilla", "-e", code, lib], cwd=root, check=True)


def post(root, args):
    p = guard.live(args.pr)
    landed, tree = identity(root)
    guard.require(
        p["state"] == "MERGED"
        and p["number"] == args.pr
        and p["baseRefName"] == "dev"
        and p["headRefOid"] == args.head
        and p["mergeCommit"]["oid"] == landed
        and tree == args.tree,
        "MERGE-DRIFT: wrong PR or checkout",
    )
    guard.verify_tree(p["mergeCommit"], [args.base], args.tree)
    guard.require(
        git(root, "rev-parse", "HEAD^").decode().strip() == args.base
        and not git(root, "status", "--porcelain", "-uall"),
        "MERGE-DRIFT: parent or dirty checkout",
    )
    git(root, "merge-base", "--is-ancestor", landed, "origin/dev")
    if (
        not args.full
        and (p.get("headRepository") or {}).get("nameWithOwner") == guard.REPO
        and p["headRefName"].startswith(("feature/", "codex/", "claude/", "fix/"))
        and not re.search(
            r"(^|[-/_.])(release|hotfix|main|dev)([-/_.0-9]|$)",
            p["headRefName"],
            re.IGNORECASE,
        )
        and docs_only(root, args.base, landed)
    ):
        try:
            if private_directory(args.evidence):
                receipt = json.loads(
                    secure_file(args.evidence / "receipt.json").read_text()
                )
                if (
                    receipt["artifacts"] == hashes(args.evidence)
                    and verified_logs(args.evidence, args.head, args.tree)
                    and reusable(
                        receipt,
                        args,
                        landed,
                        snapshot(root),
                        datetime.now(timezone.utc),
                    )
                ):
                    check_docs(root)
                    if reusable(
                        receipt,
                        args,
                        landed,
                        snapshot(root),
                        datetime.now(timezone.utc),
                    ):
                        guard.require(
                            identity(root) == [landed, tree],
                            "MERGE-DRIFT: checkout moved",
                        )
                        print(
                            "Post-merge docs verified with matching full-gate evidence."
                        )
                        return
        except subprocess.CalledProcessError:
            raise
        except ERRORS as exc:
            print(f"Receipt unavailable ({type(exc).__name__}).")
    guard.local(landed)
    guard.require(identity(root) == [landed, tree], "MERGE-DRIFT: checkout moved")
    print("Full post-merge verification required.")
    full_checks(root)
    guard.local(landed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    before = modes.add_parser("pre")
    before.add_argument("base", type=oid)
    before.add_argument("evidence", type=Path)
    after = modes.add_parser("post")
    after.add_argument("pr", type=int)
    for name in ("head", "base", "tree"):
        after.add_argument(name, type=oid)
    after.add_argument("evidence", type=Path)
    after.add_argument("--full", action="store_true")
    args = parser.parse_args()
    if args.mode == "post" and args.pr <= 0:
        parser.error("provide a positive PR number")
    local_vars = git(Path.cwd(), "rev-parse", "--local-env-vars").decode().splitlines()
    if any(key in os.environ for key in local_vars):
        parser.error("Git repository environment overrides are unsupported")
    root = Path(git(Path.cwd(), "rev-parse", "--show-toplevel").decode().strip())
    if root != Path.cwd().resolve():
        parser.error("run this command from the source checkout root")
    if args.evidence.resolve().is_relative_to(root):
        parser.error("write evidence outside the source checkout")
    try:
        if args.mode == "pre":
            pre(root, args.base, args.evidence)
        else:
            post(root, args)
    except ERRORS as exc:
        raise SystemExit(f"Verification failed: {exc}") from None


if __name__ == "__main__":
    main()
