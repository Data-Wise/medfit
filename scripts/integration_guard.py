"""Read live PR state. Never push, approve or merge."""

import argparse
import json
import re
import subprocess

REPO = "Data-Wise/medfit"
QUERY = """
query($n:Int!) {
 repository(owner:"Data-Wise",name:"medfit") {
  nameWithOwner
  pullRequest(number:$n) {
   number state isDraft mergeable mergeStateStatus headRefName baseRefName
   headRefOid baseRefOid body updatedAt
   commits(last:1) { nodes { commit { oid statusCheckRollup { state } } } } headRepository { nameWithOwner }
   reviewThreads(first:100) { pageInfo { hasNextPage } nodes { isResolved } }
   potentialMergeCommit { tree { oid } parents(first:2) { nodes { oid } } }
   mergeCommit { oid tree { oid } parents(first:2) { nodes { oid } } }
  }
 }
}"""


def run(*args):
    return subprocess.check_output(args, text=True, timeout=45).strip()


def require(ok, why):
    if not ok:
        raise ValueError(why)


def live(pr):
    response = json.loads(
        run("gh", "api", "graphql", "-f", "query=" + QUERY, "-F", f"n={pr}")
    )
    require(not response.get("errors"), "incomplete GitHub result")
    repo = response["data"]["repository"]
    require(repo["nameWithOwner"] == REPO, "wrong repository")
    return repo["pullRequest"]


def local(sha):
    require(
        run("git", "rev-parse", "HEAD") == sha
        and not run("git", "status", "--porcelain", "-uall"),
        "dirty or wrong checkout",
    )


def pre(a):
    local(a.head)
    first = live(a.pr)
    checks = json.loads(
        run("gh", "pr", "checks", str(a.pr), "--repo", REPO, "--json", "name,state")
    )
    last = live(a.pr)
    require(first == last, "PR changed during inspection")
    local(a.head)
    return validate(a, last, checks)


def validate(a, p, checks):
    if a.auto_created_pr is not None:
        require(
            a.auto_created_pr == f"https://github.com/{REPO}/pull/{a.pr}"
            and a.branch.startswith(("feature/", "codex/", "claude/", "fix/"))
            and not re.search(
                r"(^|[-/_.])(release|hotfix|main|dev)([-/_.0-9]|$)",
                a.branch,
                re.IGNORECASE,
            ),
            "ineligible auto scope",
        )
    require(
        p["number"] == a.pr
        and p["headRepository"]["nameWithOwner"] == REPO
        and p["headRefName"] == a.branch
        and p["baseRefName"] == "dev",
        "wrong PR scope",
    )
    require(
        p["headRefOid"] == a.head and p["baseRefOid"] == a.base, "head or base moved"
    )
    require(
        p["state"] == "OPEN"
        and p["isDraft"] is False
        and p["mergeable"] == "MERGEABLE"
        and p["mergeStateStatus"] == "CLEAN",
        "not ready",
    )
    threads = p["reviewThreads"]
    require(
        threads["pageInfo"]["hasNextPage"] is False
        and all(t["isResolved"] is True for t in threads["nodes"]),
        "unresolved or incomplete threads",
    )
    (tip,) = p["commits"]["nodes"]
    require(
        tip["commit"]["oid"] == a.head
        and tip["commit"]["statusCheckRollup"]["state"] == "SUCCESS"
        and checks
        and set(a.check) <= {c["name"] for c in checks}
        and all(
            c["state"] == "SUCCESS"
            or (c["state"] == "SKIPPED" and c["name"] not in a.check)
            for c in checks
        ),
        "missing or unsuccessful checks",
    )
    verify_tree(p["potentialMergeCommit"], [a.base, a.head], a.tree)
    if a.auto_created_pr is not None:
        return "State verified for auto scope. Confirm task mode and ownership."
    return "State verified. Manual merge approval required."


def verify_tree(commit, parents, tree):
    require(
        [n["oid"] for n in commit["parents"]["nodes"]] == parents
        and commit["tree"]["oid"] == tree,
        "MERGE-DRIFT: parent or tree",
    )


def post(a):
    p = live(a.pr)
    require(
        p["state"] == "MERGED"
        and p["number"] == a.pr
        and p["baseRefName"] == "dev"
        and p["headRefOid"] == a.head,
        "MERGE-DRIFT: PR identity",
    )
    commit = p["mergeCommit"]
    verify_tree(commit, [a.base], a.tree)
    local(commit["oid"])
    return "Parent and tree verified. Downstream blocked pending target checks and local final gates."


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=["pre", "post"])
    parser.add_argument("pr", type=int)
    for key in ("head", "base", "tree"):
        parser.add_argument(key)
    parser.add_argument(
        "--auto-created-pr", help="URL returned by this task's PR creation"
    )
    parser.add_argument("--branch")
    parser.add_argument("--check", action="append")
    args = parser.parse_args()
    if args.pr <= 0 or not all(
        re.fullmatch("[0-9a-f]{40}", x) for x in (args.head, args.base, args.tree)
    ):
        parser.error("positive PR and full reviewed object IDs required")
    if args.mode == "pre" and (
        not args.branch or not args.check or args.branch in ("main", "dev")
    ):
        parser.error("feature branch and expected checks required")
    try:
        print(pre(args) if args.mode == "pre" else post(args))
    except (
        ValueError,
        KeyError,
        TypeError,
        subprocess.SubprocessError,
        OSError,
    ) as error:
        raise SystemExit(f"MERGE-BLOCKED: {error}")
