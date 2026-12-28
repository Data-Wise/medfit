"""List verification obligations offline. Never run or authorize checks."""

import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

TIMEOUT = 3  # seconds per git call
MAX_GUIDE_BYTES = 16 * 1024 * 1024
GUIDE_PATH = "scripts/README.md"
_SHA_RE = re.compile(r"[0-9a-f]{40}(?:[0-9a-f]{24})?")

_GIT_PREFIX = (
    "git",
    "--no-pager",
    "--no-optional-locks",
    "-c",
    "core.fsmonitor=false",
    "-c",
    "diff.relative=false",
    "-c",
    "diff.renames=false",
)


def _env() -> dict[str, str]:
    env = dict(os.environ)
    for key in list(env):
        if key.startswith("GIT_"):
            del env[key]
    env.update(
        GIT_NO_REPLACE_OBJECTS="1",
        GIT_OPTIONAL_LOCKS="0",  # no index refresh writes
        GIT_NO_LAZY_FETCH="1",  # never fetch missing objects from a promisor remote
        GIT_TERMINAL_PROMPT="0",
        GIT_PAGER="cat",
        LC_ALL="C",
    )
    return env


def git(*args: str) -> bytes:
    """Run git in the current cwd; return stdout bytes. Raises on failure or timeout."""
    return subprocess.run(
        [*_GIT_PREFIX, *args],
        stdin=subprocess.DEVNULL,
        capture_output=True,
        env=_env(),
        timeout=TIMEOUT,
        check=True,
    ).stdout


def parse_raw(data: bytes) -> list[list[str]]:
    """Parse `git diff --raw -z --no-renames` output into sorted [status, path] pairs."""
    tokens = data.split(b"\0")
    if tokens[-1]:
        raise ValueError("truncated diff")
    if tokens:
        tokens.pop()
    out: list[list[str]] = []
    i = 0
    while i < len(tokens):
        meta = tokens[i]
        if not meta.startswith(b":"):
            raise ValueError(f"expected raw metadata, got {meta[:40]!r}")
        fields = meta[1:].split(b" ")
        if len(fields) != 5:
            raise ValueError(f"malformed raw metadata: {meta[:80]!r}")
        status = fields[4].decode("ascii")
        if not status or status[0] in "RC":
            raise ValueError(f"unexpected rename/copy status: {status!r}")
        if i + 1 >= len(tokens):
            raise ValueError("missing path after metadata")
        path = tokens[i + 1].decode("utf-8")
        out.append([status, path])
        i += 2
    out.sort(key=lambda c: (c[1], c[0]))
    return out


def snapshot(base: str, post: bool) -> tuple[str, str, bool, list[list[str]], str]:
    """Return (head, tree, clean, changes, left commit).

    post=False (PR): changes = merge-base(base, HEAD)..HEAD.
    post=True: HEAD's first parent must equal base; changes = base..HEAD.
    clean is False if the worktree has any tracked change or untracked file.
    """
    base = base.strip().lower()
    if not _SHA_RE.fullmatch(base):
        raise ValueError("base must be a full lowercase hex SHA")

    head = git("rev-parse", "--verify", "HEAD^{commit}").decode().strip()
    tree = git("rev-parse", "--verify", "HEAD^{tree}").decode().strip()

    if post:
        parents = git("rev-list", "--parents", "-n", "1", head).decode().split()[1:]
        if not parents:
            raise ValueError("HEAD has no parent")
        if parents[0] != base:
            raise ValueError(f"first parent {parents[0]} does not match base {base}")
        left = parents[0]
    else:
        (left,) = git("merge-base", "--all", base, head).decode().split()

    status = git(
        "status",
        "--porcelain=v1",
        "-z",
        "--untracked-files=all",
        "--ignore-submodules=none",
    )
    clean = not status

    raw = git(
        "diff",
        "--raw",
        "-z",
        "--no-renames",
        "--no-ext-diff",
        "--no-textconv",
        "--no-color",
        "--ignore-submodules=none",
        left,
        head,
        "--",
    )
    return head, tree, clean, parse_raw(raw), left


def _guide_ok(commit: str) -> bool:
    if commit.startswith("-"):
        raise ValueError(f"invalid commit: {commit!r}")
    entry = git("ls-tree", "-z", commit, "--", GUIDE_PATH)
    if not entry:
        return False
    meta, _, path = entry.rstrip(b"\0").partition(b"\t")
    if path.decode("utf-8") != GUIDE_PATH:
        return False
    parts = meta.split(b" ")
    if len(parts) != 3 or parts[0] != b"100644" or parts[1] != b"blob":
        return False
    sha = parts[2].decode("ascii")
    if int(git("cat-file", "-s", sha)) > MAX_GUIDE_BYTES:
        return False
    blob = git("cat-file", "blob", sha)
    if b"\0" in blob:
        return False
    try:
        blob.decode("utf-8")
    except UnicodeDecodeError:
        return False
    return True


def text_guide(old: str, new: str) -> bool:
    """True if scripts/README.md in both commits is a 100644 UTF-8, NUL-free blob <= 16 MiB."""
    return _guide_ok(old) and _guide_ok(new)


FIELDS = [
    "files",
    "fixtures",
    "helpers",
    "dependencies",
    "libraries",
    "toolchain",
    "platform",
    "blas",
    "options",
    "seed",
    "workers",
    "isolation",
]
LOCAL = "scripts/README.md#local-verification"
GATES = ".claude/agents/medfit-gates.md"
GUARD = "scripts/integration_guard.py"
ORCH = ".agents/skills/medfit-orchestrator/SKILL.md"
COMMANDS = {
    "quick": ["scripts/check-local.sh"],
    "quick-source": ["scripts/check-local.sh", "--tests-only"],
    "full": ["scripts/check-local.sh", "--full-tests"],
    "check-dev": ["python3.12", "scripts/check-dev.py"],
    "lint": ["Rscript", "-e", "lintr::lint_package()"],
}


def require(ok):
    if not ok:
        raise ValueError("invalid request")


def unique(pairs):
    obj = dict(pairs)
    require(len(obj) == len(pairs))
    return obj


def validate(q):
    keys = {
        "version",
        "host",
        "target",
        "stage",
        "event",
        "policy",
        "environment",
        "requests",
        "head",
        "base",
        "tree",
        "worktree",
        "changes",
    }
    require(
        type(q) is dict
        and q.keys() <= keys
        and type(q["version"]) is int
        and q["version"] == 1
    )
    require(q["host"] in ("codex", "claude") and q["policy"] == "v1")
    require(
        q["target"] in ("dev", "main") and q["stage"] in ("pre-docs", "final", "post")
    )
    require(q["event"] in ("open", "update", "run-qc", "merge"))
    require((q["event"] == "merge") == (q["stage"] == "post"))
    require(q["event"] != "run-qc" or q["target"] == "dev")
    for field in ("base", "head", "tree"):
        if field in q:
            require(_SHA_RE.fullmatch(q[field]))
    if "worktree" in q:
        require(re.fullmatch("[0-9a-f]{64}", q["worktree"]))
    env = q.setdefault("environment", {})
    require(type(env) is dict and env.keys() <= set(FIELDS))
    for value in env.values():
        require(value is None or re.fullmatch("[0-9a-f]{64}", value))
    requests = q.setdefault("requests", [])
    require(
        type(requests) is list
        and all(x in (*COMMANDS, "independent-full") for x in requests)
    )
    require(type(q.get("changes", [])) is list)
    for pair in q.get("changes", []):
        require(type(pair) is list and len(pair) == 2)
        status, path = pair
        require(
            status in ("M", "D", "A", "T")
            and type(path) is str
            and path.encode()
            and "\0" not in path
        )
        require(not set(path.split("/")) & {"", ".", ".."})


def observe(q, unknown):
    worktree = hashlib.sha256(str(Path.cwd().resolve()).encode()).hexdigest()
    if q.get("worktree") != worktree:
        unknown.add("worktree")
    declared = {tuple(x) for x in q.get("changes", [])}
    paths = declared.copy()
    risk = set()
    guide = False
    try:
        if not q.get("base") or git("rev-parse", "--show-prefix").strip():
            raise ValueError
        before = snapshot(q["base"], q["stage"] == "post")
        head, tree, clean, actual, left = before
        for key, value in (("head", head), ("tree", tree)):
            if value != q.get(key):
                unknown.add(key)
        if not clean:
            unknown.add("dirty")
        paths.update(map(tuple, actual))
        if (
            "changes" not in q
            or sorted(declared) != sorted(map(tuple, actual))
            or len(declared) != len(q["changes"])
        ):
            unknown.add("diff")
        for ref in (q["base"], head):
            manifest = git(
                "cat-file", "blob", ref + ":tests/sim/risk-files.txt"
            ).decode()
            risk.update(
                x.strip()
                for x in manifest.splitlines()
                if x.strip() and not x.startswith("#")
            )
            if not any(
                x.strip() and not x.startswith("#") for x in manifest.splitlines()
            ):
                unknown.add("risk-manifest")
        guide = ("M", GUIDE_PATH) in paths and text_guide(left, head)
        if before != snapshot(q["base"], q["stage"] == "post"):
            unknown.add("changed")
    except (OSError, subprocess.SubprocessError, ValueError):
        unknown.add("checkout")
    return paths, risk, guide


def classify(paths, risk, guide, unknown):
    names = {p for _, p in paths}
    numerical = site = qa = False
    for p in names:
        # These QA rules apply even inside planning and site directories.
        qa |= bool(re.search(r"[\x00-\x1f\x7f-\x9f]|(?:^|/)(?:configure|Makevars)", p))
        if p == GUIDE_PATH and guide:
            continue
        if p.startswith("planning/") and p.endswith(".md") or p == ".STATUS":
            continue
        # Help text and NEWS need no local site build: check-dev.py always checks the index.
        if p.startswith("man/") or p == "NEWS.md":
            qa |= p.startswith("man/")
        elif p.startswith(("pkgdown/", "vignettes/")) or p in (
            "README.md",
            "README.Rmd",
            "_pkgdown.yml",
            "index.md",
            "scripts/fix-pkgdown-404.R",
            "scripts/add-article-meta.R",
            "scripts/site-flavor.py",
        ):
            site = True
            qa |= p.startswith(("vignettes/", "scripts/"))
        elif p.startswith(("scripts/", ".github/", ".agents/", ".claude/", "tests/")):
            qa = True
            numerical |= p.startswith(("tests/sim/", "tests/testthat/"))
        elif p.startswith(("R/", "src/", "data/", "inst/")) or p in (
            "DESCRIPTION",
            "NAMESPACE",
        ):
            numerical = site = qa = True
        else:
            unknown.add("unclassified")
    if any(
        p.startswith(".github/workflows/")
        or p in (GATES, GUARD, "tests/sim/risk-files.txt")
        for p in names
    ):
        unknown.add("policy-change")
    uncertain = bool(unknown)
    high = bool(names & risk) or uncertain
    numerical |= high
    site |= uncertain
    qa |= numerical
    return names, uncertain, high, numerical, site, qa


def inventory(q):
    validate(q)
    unknown = set()
    names, uncertain, high, numerical, site, qa = classify(
        *observe(q, unknown), unknown
    )
    post = q["stage"] == "post"
    pre = q["stage"] == "pre-docs"
    main = q["target"] == "main"
    unknown.update(k for k in FIELDS if not q["environment"].get(k))
    checks = []

    def add(key, reason, rule=GATES, scope="local", requires=(), origin="policy"):
        row = {
            "id": key,
            "stage": q["stage"],
            "reason": reason,
            "rule": rule,
            "scope": scope,
            "requires": list(requires),
            "origins": [origin],
        }
        if key in COMMANDS:
            row["command"] = COMMANDS[key] + (
                ["--site"] if key == "check-dev" and site else []
            )
        checks.append(row)

    def human(key, reason, rule=ORCH):
        add(key, reason, rule, "human")

    def hosted(key, file, requires=()):
        add(
            key,
            "Verify triggered job",
            ".github/workflows/" + file + ".yaml",
            "hosted",
            requires,
        )

    if post:
        add("parent-tree", "Verify actual merge and target checks", GUARD, "live")
    if qa and not post:
        human("qa", "Review executable or verification inputs")
    if numerical:
        if not post:
            human("oracle", "Compare against an independent numerical reference")
        add("simulations", "Run simulations for affected paths")
    if not pre and not post:
        human("docs", "Check documentation consistency and spelling")
    if high:
        human(
            "risk-checklist",
            "Check manifest overlap and any applicable release exemption",
            "tests/sim/risk-tier.R",
        )
    add("focused", "Check affected tests, gate coverage, ADRs and documentation")
    if pre:
        add("lint", "Focused lint")
    else:
        if main:
            add("release", "Verify release package checks and long-tier receipt")
            human("dependents", "Verify dependent packages")
        else:
            add("check-dev", "Rforge, harness and isolated package checks", LOCAL)
        add("full", "Complete source suite", LOCAL)
        if site:
            deps = () if main else ("check-dev",)
            add(
                "links",
                "Crawl fresh site",
                "scripts/check-site-links.py",
                requires=deps,
            )
            add(
                "accessibility",
                "Review headless results and manual checks on fresh build",
                "scripts/README.md#optional-check-inventory",
                "human",
                deps,
            )
    if not post and not pre:
        add(
            "reports",
            "Validate stage reports",
            "scripts/check-agent-reports.R",
            requires=("full",),
        )
        human("review", "Independent live diff review")
    hosted_jobs(q, hosted, names, uncertain)
    explicit(q, checks, add, unknown)
    if not post and not pre:
        if not main:
            add("risk", "Verify live paths and PR body", GUARD, "live")
        required = list(dict.fromkeys(c["id"] for c in checks))
        if main:
            add(
                "release-approval",
                "Verify explicit release authorization and live checks",
                ORCH,
                "human",
                required,
            )
        else:
            add(
                "guard",
                "Recheck eligibility and potential tree",
                GUARD,
                "live",
                required,
            )
    if unknown:
        human("manual", "Resolve incomplete inputs and retain applicable checks")
    identity = {
        k: q.get(k)
        for k in (
            "version",
            "policy",
            "target",
            "stage",
            "event",
            "base",
            "head",
            "tree",
            "worktree",
            "environment",
        )
    }
    ordered = []
    done = set()
    while checks:
        ready = [c for c in checks if done.issuperset(c["requires"])]
        require(bool(ready))
        ordered.extend(sorted(ready, key=lambda c: (c["id"], c["scope"])))
        done.update(c["id"] for c in ready)
        checks = [c for c in checks if c["id"] not in done]
    conflicts = unknown & {
        "diff",
        "head",
        "tree",
        "worktree",
        "changed",
        "policy-change",
    }
    return dict(
        **identity,
        checks=ordered,
        unknowns=sorted(unknown),
        disagreements=sorted(conflicts),
        advisory=True,
    )


def hosted_jobs(q, hosted, names, uncertain):
    main = q["target"] == "main"
    post = q["stage"] == "post"
    if q["event"] == "run-qc":
        for job in ("reliability", "rest-1", "rest-2", "rest-3", "drift"):
            hosted("qc-" + job, "qc-monthly")
    if main:
        for job in (
            "macos",
            "windows",
            "ubuntu-release",
            "ubuntu-devel",
            "ubuntu-oldrel",
            "no-suggests",
        ):
            hosted(job, "R-CMD-check")
        hosted("hosted-lint", "lint")
        hosted("coverage-scope", "test-coverage")
        hosted("coverage", "test-coverage", ("coverage-scope",))
        if (
            post
            or uncertain
            or not names
            or any(not p.startswith(("planning/", "tests/", ".claude/")) for p in names)
        ):
            hosted("pkgdown", "pkgdown")
        if not post:
            hosted("hosted-risk", "risk-tier")
            for group, count in (("reliability", 6), ("rest", 3)):
                shards = [f"{group}-{n + 1}" for n in range(count)]
                for job in shards:
                    hosted(job, "gates")
                hosted(group, "gates", shards)


def explicit(q, checks, add, unknown):
    for index, requested in enumerate(q["requests"]):
        origin = f"request-{index}"
        key = requested.removeprefix("independent-")
        match = next(
            (c for c in checks if c["id"] == key and not c.get("independent")), None
        )
        if not unknown and match and key == requested:
            match["origins"].append(origin)
        else:
            add(key, "Explicit request", LOCAL, origin=origin)
            if key != requested:
                checks[-1]["independent"] = True
    repeated = {k for k in COMMANDS if sum(c["id"] == k for c in checks) > 1}
    for c in checks:
        if c["id"] == "quick-source" and "quick" in q["requests"]:
            if not unknown:
                c["contained_by"] = "quick"
            else:
                c["possible_overlap"] = "quick"
        if unknown and c["id"] in repeated:
            c["possible_overlap"] = c["id"]


def main():
    if sys.argv[1:] in (["--help"], ["-h"]):
        print("Usage: check_selection.py --input REQUEST.json")
        return 0
    if len(sys.argv) != 3 or sys.argv[1] != "--input":
        print("Expected --input REQUEST.json", file=sys.stderr)
        return 1
    try:
        report = inventory(
            json.loads(
                Path(sys.argv[2]).read_text(encoding="utf-8"), object_pairs_hook=unique
            )
        )
    except (ValueError, TypeError, KeyError, OSError, RecursionError):
        print("Invalid advisory request. Keep normal verification.", file=sys.stderr)
        return 1
    print(json.dumps(report, sort_keys=True))
    return 2 if report["unknowns"] else 0


if __name__ == "__main__":
    sys.exit(main())
