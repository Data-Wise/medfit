#!/usr/bin/env python3
"""Local replacement for the routine dev-PR lint and pkgdown CI (scripts/check-dev.py).

Mirrors .github/workflows/lint.yaml with Rforge: harness contract scripts, risk-tier
fixtures, an isolated install of this exact tree, docaudit (advisory), lintr, and
pkgdown::check_pkgdown(), R CMD check --as-cran. --site adds a pkgdown build in a disposable copy.
Not run here: the medfit source test suite (tier 1 hosted-mode run, tier 2 scripts/check-local.sh --full-tests).

Usage: python3.12 scripts/check-dev.py [--site]
Env:   RFORGE_ROOT (default ~/projects/dev-tools/rforge). The package check runs with the CRAN
       incoming feasibility checks off and R_DEFAULT_INTERNET_TIMEOUT=120 unless set: those checks
       read CRAN over the network and belong to the release check. A check that fails only on
       network messages is retried once.
Exit:  0 all required steps pass; 1 otherwise.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
RFORGE = Path(os.environ.get("RFORGE_ROOT", "~/projects/dev-tools/rforge")).expanduser().resolve()
HARNESS = [
    ["python3", "scripts/harness_parity.py"],
    ["python3", "scripts/test-integration-guard.py"],
    ["python3.12", "-B", "scripts/test-check-merge-evidence.py"],
    ["python3", "scripts/test-harness-receipts.py"],
    ["python3", "-B", "scripts/test-site-flavor.py"],
    ["python3", "scripts/test-check-dev.py"],
    ["python3", "-B", "scripts/test-check-planning-docs.py"],
    ["python3", "scripts/check-planning-docs.py"],
    ["sh", "scripts/test-risk-tier.sh"],
]
failures: list[str] = []
# Dev-mode defaults for R CMD check; an explicit environment value wins.
CHECK_DEFAULTS = {
    "_R_CHECK_CRAN_INCOMING_": "false",
    "_R_CHECK_CRAN_INCOMING_REMOTE_": "false",
    "R_DEFAULT_INTERNET_TIMEOUT": "120",
}
NETWORK = re.compile(r"unable to access index for repository|cannot open URL '?https?://|"
                     r"Timeout of \d+ seconds was reached|(Connection|Operation) timed out|"
                     r"Could not resolve host|/PACKAGES(\.in|\.gz|\.rds)?\b")


def fail(msg: str) -> None:
    failures.append(msg)
    print(f"FAIL  {msg}")


def run(cmd, cwd, env=None, log=None):
    p = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True)
    if log:
        Path(log).write_text(f"$ {' '.join(map(str, cmd))}\n--stdout--\n{p.stdout}\n--stderr--\n{p.stderr}")
    return p


def parse_json(text: str):
    try:
        obj = json.loads(text)
        return obj if isinstance(obj, dict) else None
    except ValueError:
        return None


def rforge(module: str, args: list[str], out: Path, name: str, env: dict):
    """Run `sys.executable -m lib.<module>` from RFORGE_ROOT with an absolute --path."""
    p = run([sys.executable, "-m", f"lib.{module}", *args], RFORGE, env, out / f"{name}.log")
    env_json = parse_json(p.stdout)
    if env_json is not None:
        (out / f"{name}.json").write_text(json.dumps(env_json, indent=2))
    print(f"      {name}: exit {p.returncode}; evidence {out / (name + '.json')}")
    return p, env_json


def check_env(env: dict) -> dict:
    """The environment for the package check: CHECK_DEFAULTS under explicit values."""
    return {**CHECK_DEFAULTS, **env}


def network_only(chk) -> bool:
    """True when the check's errors and warnings exist and every one names a network failure."""
    c = (chk or {}).get("check", {})
    texts = [str(x) for k in ("errors", "warnings") for x in (c.get(k) or [])]
    return bool(texts) and all(NETWORK.search(x) for x in texts)


def judge_check(p, chk) -> list[str]:
    """The failure messages for one R CMD check envelope (empty when it passes)."""
    if chk is None:
        return ["check emitted no envelope"]
    msgs = []
    c = chk.get("check", {})
    if chk.get("status") not in ("ok", "warn") or p.returncode:
        msgs.append(f"check status {chk.get('status')}, exit {p.returncode}")
    if not c.get("exit_status") or any(s != 0 for s in c["exit_status"]):
        msgs.append("missing or nonzero R CMD check status")
    if not all(isinstance(c.get(k), list) for k in ("errors", "warnings", "notes")):
        msgs.append("missing check results")
    if chk.get("incomplete") is not False or chk.get("output_format") != "json":
        msgs.append(f"check incomplete (output_format={chk.get('output_format')})")
    if c.get("errors"):
        msgs.append(f"check errors: {len(c['errors'])}")
    if c.get("warnings"):
        msgs.append(f"check warnings: {len(c['warnings'])}")
    logs = c.get("log_paths") or []
    if not logs or not all(Path(x).is_file() for x in logs):
        msgs.append(f"check logs missing: {logs}")
    return msgs


def run_check(out: Path, cenv: dict):
    """R CMD check --as-cran, retried once when it fails only on network messages."""
    args = ["--kind", "check", "--path", str(REPO), "--as-cran"]
    p, chk = rforge("rcmd", args, out, "check", cenv)
    if judge_check(p, chk) and network_only(chk):
        print("      network-only check failure; retrying once (first run kept as check-network.*)", flush=True)
        for ext in ("log", "json"):
            if (out / f"check.{ext}").is_file():
                shutil.copyfile(out / f"check.{ext}", out / f"check-network.{ext}")
        p, chk = rforge("rcmd", args, out, "check", cenv)
    return p, chk


def findings_of(report: dict) -> list[dict]:
    got = list(report.get("findings", []))
    for sub in report.get("packages", []):
        got += findings_of(sub)
    return got


def description(root: Path) -> tuple[str, str]:
    txt = (root / "DESCRIPTION").read_text()
    return (re.search(r"^Package:\s*(\S+)", txt, re.M).group(1),
            re.search(r"^Version:\s*(\S+)", txt, re.M).group(1))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--site", action="store_true", help="also build pkgdown in a disposable copy")
    ns = ap.parse_args()

    if not all((RFORGE / "lib" / mod).is_file() for mod in ("rcmd.py", "docaudit.py")):
        print(f"RFORGE_ROOT not usable: {RFORGE}")
        return 1
    out = Path(tempfile.mkdtemp(prefix="medfit-check-dev-"))
    print(f"evidence dir: {out}", flush=True)
    run(["git", "status", "--short", "--branch"], REPO, log=out / "status.log")
    run(["git", "rev-parse", "HEAD", "HEAD^{tree}"], REPO, log=out / "source.log")
    print(f"Rforge: {RFORGE}, Python: {sys.executable}, R: {shutil.which('R')}")
    pkg, version = description(REPO)

    # 1. Harness contracts (lint.yaml "Check harness contracts" + "Exercise risk-tier merge fixtures")
    print("[1/5] harness contracts")
    for i, cmd in enumerate(HARNESS):
        p = run(cmd, REPO, log=out / f"harness-{i}.log")
        if p.returncode:
            fail(f"{' '.join(cmd)} exited {p.returncode} (log {out / f'harness-{i}.log'})")
        if "check-planning-docs.py" in cmd[-1]:
            for line in p.stdout.splitlines():
                if line.startswith(("FAIL", "note:")):
                    print(f"      {line}")

    if failures:
        return finish(out)

    # 2. Isolated install of this exact tree
    print("[2/5] isolated install")
    lib = out / "lib"
    lib.mkdir(exist_ok=True)
    inst = run(["R", "CMD", "INSTALL", f"--library={lib}", str(REPO)], REPO, log=out / "install.log")
    if inst.returncode:
        fail(f"R CMD INSTALL exited {inst.returncode} (log {out / 'install.log'})")
        return finish(out)
    env = {**os.environ, "R_LIBS": os.pathsep.join(filter(None, [str(lib), os.environ.get("R_LIBS", "")]))}
    probe = run(["Rscript", "-e",
                 f'cat(find.package("{pkg}"), as.character(packageVersion("{pkg}")), sep = "\\n")'],
                REPO, env, out / "probe.log")
    got = probe.stdout.strip().splitlines()
    if probe.returncode or len(got) != 2 or Path(got[0]).resolve().parent != lib.resolve() or got[1] != version:
        fail(f"fresh R does not resolve the isolated install: {probe.stdout.strip()!r} {probe.stderr.strip()[:200]}")
        return finish(out)
    print(f"      resolves {got[0]} {got[1]}")

    # 3. docaudit (advisory unless the audit itself failed)
    print("[3/5] docaudit --package-only")
    p, doc = rforge("docaudit", ["--path", str(REPO), "--package-only", "--format", "json"], out, "docaudit", env)
    if not doc or doc.get("status") not in ("ok", "warn") or p.returncode:
        fail("docaudit failed or returned no valid report")
    else:
        if doc.get("audit_failed") or doc.get("incomplete") is not False or doc.get("audited") is not True:
            fail("docaudit incomplete or failed")
        sev = [f for f in findings_of(doc) if f.get("severity") in ("error", "warn")]
        if any(f["severity"] == "error" for f in sev):
            fail("docaudit reported error-severity findings")
        for f in sev[:25]:
            print(f"      advisory {f['severity']}: {f['file']}:{f['line']} [{f['check']}] {f['message']}")
        if len(sev) > 25:
            print(f"      ... {len(sev) - 25} more in docaudit.json")
        for m in doc.get("messages", []):
            print(f"      note: {m}")

    # The site index: an export missing from _pkgdown.yml stops the dev deploy, and R CMD check cannot see it.
    check_site_index(out, env)

    # 4. lint, then check --as-cran
    print("[4/5] lint and package check", flush=True)
    p, lint = rforge("rcmd", ["--kind", "lint", "--path", str(REPO)], out, "lint", env)
    if lint is None or lint.get("status") not in ("ok", "warn") or lint.get("incomplete") or p.returncode:
        fail("lint errored or emitted no envelope")
    elif lint.get("engine_missing"):
        fail(f"lint engine missing: {lint['engine_missing']}")
    elif lint.get("lint", {}).get("count", 1) != 0:
        fail(f"lintr found {lint.get('lint', {}).get('count', 'unknown')} issue(s); see {out / 'lint.json'}")

    if failures:
        return finish(out)
    print("      R CMD check --as-cran", flush=True)
    p, chk = run_check(out, check_env(env))
    for m in judge_check(p, chk):
        fail(m)
    if chk is not None:
        c = chk.get("check", {})
        for x in c.get("log_paths") or []:
            print(f"      check log: {x}")
        for n in c.get("notes_classified", []):
            print(f"      note [{n.get('kind')}]: {str(n.get('text'))[:160]}")

    if ns.site:
        build_site(out, env)
    return finish(out)


def check_site_index(out, env):
    """Fail when _pkgdown.yml does not index every topic and article (about 30 s, no site build)."""
    print("      pkgdown::check_pkgdown()", flush=True)
    log = out / "site-index.log"
    if run(["Rscript", "-e", "pkgdown::check_pkgdown()"], REPO, env, log).returncode:
        fail(f"pkgdown::check_pkgdown() failed; see {log}")


def build_site(out, env):
    """Exercise the PR build steps in a disposable copy, without deployment."""
    print("[5/5] pkgdown build", flush=True)
    copy = out / "site-src"
    shutil.copytree(REPO, copy, ignore=shutil.ignore_patterns(
        ".git", "_agents_workspace", "*.Rcheck", "docs", ".Rproj.user",
        ".worktrees", "CLAUDE.md", "AGENTS.md"))
    steps = [
        ["Rscript", "scripts/test-fix-pkgdown-404.R"],
        ["Rscript", "scripts/test-add-article-meta.R"],
        ["Rscript", "-e", "pkgdown::build_site_github_pages(new_process = FALSE, install = FALSE)"],
        ["Rscript", "scripts/fix-pkgdown-404.R", "docs"],
        ["Rscript", "scripts/add-article-meta.R", "docs"],
    ]
    for i, cmd in enumerate(steps):
        log = out / f"site-{i}.log"
        if run(cmd, copy, env, log).returncode:
            fail(f"site step failed: {log}")
            return
    if not any((copy / "docs" / index).is_file() for index in ("index.html", "dev/index.html")):
        fail("pkgdown produced no homepage")


def finish(out: Path) -> int:
    print("-" * 60)
    if failures:
        print(f"check-dev: {len(failures)} failure(s); evidence {out}")
        return 1
    print(f"check-dev: PASS; evidence {out}")
    print("Next, tier 1: CI=true NOT_CRAN=true Rscript -e 'devtools::test()', then git checkout -- tests/testthat/_snaps")
    print("Or tier 2 instead (risk files, R/sem-*.R, conditions, gates): sh scripts/check-local.sh --full-tests")
    return 0


if __name__ == "__main__":
    sys.exit(main())
