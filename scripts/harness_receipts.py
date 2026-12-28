"""Advisory comparison of review receipts and independent provider records."""

import argparse
import json
import re
from pathlib import Path

ROUTES = {
    "code": "sonnet",
    "tests": "sonnet",
    "architecture": "opus",
    "planning": "opus",
    "math": "opus",
    "statistics": "opus",
    "proof": "opus",
}


def require(test, reason):
    if not test:
        raise ValueError(reason)


def validate(subject, needs, receipts, provider):
    require(
        re.fullmatch(r"[0-9a-f]{40}|sha256:[0-9a-f]{64}", subject), "invalid subject"
    )
    require(
        needs and len(needs) == len(set(needs)) and set(needs) == set(receipts),
        "missing or extra review",
    )
    seen = set()
    for kind in needs:
        family = ROUTES[kind]
        r = receipts[kind]
        job = r["id"]
        require(
            isinstance(job, str) and job.strip() and job not in seen,
            "missing or reused job",
        )
        seen.add(job)
        p = provider[job]
        require(
            r["subject"] == subject and r["outcome"] == "pass",
            "stale or incomplete review",
        )
        for k in (
            "subject",
            "requested",
            "effective",
            "effort",
            "outcome",
            "reviewer",
            "scope",
        ):
            require(
                isinstance(r[k], str) and r[k].strip() and p[k] == r[k],
                f"provider mismatch: {k}",
            )
        require(
            p["scope"] == kind
            and r["reviewer"] != r["implementer"]
            and r["implementer"].strip(),
            "independence or scope",
        )
        require(
            r["requested"] == family
            and re.fullmatch("claude-" + family + r"(-[0-9]+)+", r["effective"]),
            "wrong model",
        )
        require(
            r["effort"]
            in (["high"] if family == "sonnet" else ["low", "medium", "high", "max"]),
            "wrong effort",
        )
        if kind == "proof":
            require(
                r["skill"] in {"math-proof:solo", "math-proof:siege"}
                and p["skill"] == r["skill"]
                and r["evidence"].strip()
                and p["evidence"] == r["evidence"],
                "proof invocation missing",
            )


def unique(items):
    obj = dict(items)
    require(len(items) == len(obj), "duplicate field")
    return obj


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("subject")
    parser.add_argument("receipts", type=Path)
    parser.add_argument("provider", type=Path)
    parser.add_argument("needs", nargs="+", choices=ROUTES)
    a = parser.parse_args()
    try:
        validate(
            a.subject,
            a.needs,
            json.loads(a.receipts.read_text(), object_pairs_hook=unique),
            json.loads(a.provider.read_text(), object_pairs_hook=unique),
        )
    except (KeyError, TypeError, AttributeError, ValueError, OSError) as exc:
        raise SystemExit(f"Incomplete review: {exc}")
    print("Records match. Verify provenance independently.")
