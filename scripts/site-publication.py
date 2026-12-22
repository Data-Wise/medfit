#!/usr/bin/env python3
"""Guard Pages writers and verify the files served for a release."""

import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import urlopen

MANIFEST = "site-build.json"
ASSETS = ("index.html", "pkgdown.js", "reference/index.html", "articles/index.html")


def current(event, ref, sha):
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("expected a full source SHA")
    destinations = {
        ("push", "refs/heads/main"): "root",
        ("workflow_dispatch", "refs/heads/main"): "root",
        ("workflow_dispatch", "refs/heads/dev"): "dev",
        ("push", "refs/heads/dev"): "dev",
    }
    destination = destinations.get((event, ref))
    if destination is None:
        raise ValueError("only main and dev pushes and manual main or dev runs can publish")
    listing = subprocess.check_output(
        ["git", "ls-remote", "--exit-code", "origin", ref], text=True
    )
    # ls-remote matches by suffix, so x/refs/heads/dev also answers; keep the exact ref only.
    rows = [line.split() for line in listing.splitlines()]
    rows = [row for row in rows if len(row) == 2 and row[1] == ref]
    if len(rows) != 1 or not re.fullmatch(r"[0-9a-f]{40}", rows[0][0]):
        raise ValueError("expected one tip for the source branch")
    if rows[0][0] != sha:
        # A newer dev push owns the site; this run has nothing to publish. Every
        # other writer still fails, so a moved main stays a visible error.
        if (event, ref) == ("push", "refs/heads/dev"):
            return "superseded"
        raise ValueError("the source branch moved; run publication again at its tip")
    checked_out = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], text=True
    ).strip()
    if checked_out != sha:
        raise ValueError("the checkout does not match the run SHA")
    return destination


def read_asset(site, name):
    if urlsplit(site).scheme == "https":
        with urlopen(f"{site.rstrip('/')}/{name}", timeout=15) as response:
            return response.read()
    return (Path(site) / name).read_bytes()


def evidence(site, sha, version, destination):
    if not re.fullmatch(r"[0-9a-f]{40}", sha) or not re.fullmatch(
        r"[0-9]+\.[0-9]+\.[0-9]+(?:\.[0-9]+)?", version
    ):
        raise ValueError("expected a full source SHA and package version")
    if destination == "root" and version.count(".") != 2:
        raise ValueError("the root site requires a release version")
    files = {name: read_asset(site, name) for name in ASSETS}
    if not all(files.values()):
        raise ValueError("the build contains an empty publication file")
    label = rf'<small class="nav-text [^"]*"[^>]*>\s*{re.escape(version)}\s*</small>'
    if not re.search(label, files["index.html"].decode()):
        raise ValueError("the generated homepage does not show the expected version")
    return {
        "source": sha,
        "version": version,
        "destination": destination,
        "sha256": {
            name: hashlib.sha256(content).hexdigest() for name, content in files.items()
        },
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    admit = commands.add_parser("current")
    for name in ("event", "ref", "sha"):
        admit.add_argument(name)
    for mode in ("stamp", "verify"):
        command = commands.add_parser(mode)
        for name in ("site", "sha", "version"):
            command.add_argument(name)
        command.add_argument("destination", choices=("root", "dev"))
    args = parser.parse_args()
    try:
        if args.action == "current":
            print(current(args.event, args.ref, args.sha))
        elif args.action == "stamp":
            expected = evidence(args.site, args.sha, args.version, args.destination)
            (Path(args.site) / MANIFEST).write_text(
                json.dumps(expected, sort_keys=True) + "\n"
            )
        else:
            recorded = json.loads(read_asset(args.site, MANIFEST))
            if recorded != evidence(
                args.site, args.sha, args.version, args.destination
            ):
                raise ValueError(
                    "publication source, version, destination or asset hash differs"
                )
            print(f"Verified {args.destination} site for {args.version} at {args.sha}")
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"site publication: {exc}\n")


if __name__ == "__main__":
    main()
