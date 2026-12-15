"""Run the full source suite in two disposable checkouts."""

import collections
import os
import re
import signal
import subprocess
import sys
from pathlib import Path

TOTALS = re.compile(
    r"^test_totals files=(\d+) blocks=(\d+) passed=(\d+) failed=(\d+) "
    r"errors=(\d+) warnings=(\d+) skipped=(\d+)$",
    re.MULTILINE,
)


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True)


def partitions(root):
    tests = root / "tests/testthat"
    files = sorted(p.name for p in tests.glob("test*") if p.suffix.lower() == ".r")
    if len(files) < 2 or any(
        not re.fullmatch(r"test-[\w-]+\.R", f, re.ASCII) for f in files
    ):
        raise ValueError("unsupported test file layout")
    local = set((tests / "local-only-tests.txt").read_text().splitlines())
    ordered = sorted(files, key=lambda f: f not in local)
    return ordered[::2], ordered[1::2]


def inspect(log, files, status):
    totals = TOTALS.findall(log)
    if len(totals) != 1:
        raise ValueError("missing or ambiguous worker totals")
    values = list(map(int, totals[0]))
    if values[3] or values[4]:
        return 1, values
    seen = re.findall(r'^test_file finish file="([^"]+)" seconds=', log, re.MULTILINE)
    if (
        status
        or values[0] != len(files)
        or not values[1]
        or collections.Counter(seen) != collections.Counter(files)
    ):
        raise ValueError("incomplete worker results")
    return 0, values


def run(root, work, head):
    if (
        git(root, "status", "--porcelain")
        or git(root, "rev-parse", "HEAD").strip() != head
    ):
        raise ValueError("parallel mode requires the original clean checkout")
    jobs = []
    groups = partitions(root)
    env = dict(os.environ, TESTTHAT_PARALLEL="false")
    for key in (
        "OMP_NUM_THREADS",
        "OPENBLAS_NUM_THREADS",
        "VECLIB_MAXIMUM_THREADS",
        "MKL_NUM_THREADS",
        "BLIS_NUM_THREADS",
    ):
        env[key] = "1"
    for index, files in enumerate(groups):
        clone = work / f"worker-{index + 1}"
        subprocess.run(
            [
                "git",
                "clone",
                "--quiet",
                "--shared",
                "--no-checkout",
                "--",
                str(root),
                str(clone),
            ],
            check=True,
        )
        git(clone, "checkout", "--quiet", "--detach", head)
        temp = work / f"tmp-{index + 1}"
        temp.mkdir()
        manifest = work / f"files-{index + 1}"
        manifest.write_text("\n".join(files) + "\n")
        jobs.append((clone, temp, manifest, files))
    workers = []
    try:
        for clone, temp, manifest, _ in jobs:
            with (work.parent / f"{clone.name}.log").open("w") as log:
                workers.append(
                    subprocess.Popen(
                        [
                            "Rscript",
                            "-e",
                            "source(commandArgs(TRUE)[1L])",
                            "scripts/check-local-tests.R",
                            str(manifest),
                        ],
                        cwd=clone,
                        env=dict(env, TMPDIR=str(temp)),
                        stdout=log,
                        stderr=subprocess.STDOUT,
                        start_new_session=True,
                    )
                )
        codes = [worker.wait() for worker in workers]
    finally:
        for worker in workers:
            if worker.poll() is None:
                try:
                    os.killpg(worker.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                worker.wait()
    aggregate = [0] * 7
    failure = False
    discrepancy = None
    for (clone, _, _, files), code in zip(jobs, codes):
        path = work.parent / f"{clone.name}.log"
        print(f"Parallel worker log: {path}", flush=True)
        try:
            status, totals = inspect(path.read_text(errors="replace"), files, code)
            failure |= bool(status)
            aggregate = [a + b for a, b in zip(aggregate, totals)]
            if git(clone, "status", "--porcelain") or git(
                clone, "ls-files", "--others", "--", "tests/testthat/_snaps"
            ):
                raise ValueError("worker changed source files or snapshots")
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            discrepancy = exc
    if failure:
        return 1
    if discrepancy:
        raise discrepancy
    if git(root, "rev-parse", "HEAD").strip() != head or git(
        root, "status", "--porcelain"
    ):
        raise ValueError("source changed during parallel verification")
    print(
        "test_totals "
        + " ".join(
            f"{key}={value}"
            for key, value in zip(
                (
                    "files",
                    "blocks",
                    "passed",
                    "failed",
                    "errors",
                    "warnings",
                    "skipped",
                ),
                aggregate,
            )
        )
    )
    return 0


def interrupt(signum, _frame):
    raise SystemExit(128 + signum)


if __name__ == "__main__":
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, interrupt)
    try:
        result = run(Path.cwd(), Path(sys.argv[1]), sys.argv[2])
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print(f"Parallel verification unavailable: {exc}", file=sys.stderr)
        result = 2
    sys.exit(result)
