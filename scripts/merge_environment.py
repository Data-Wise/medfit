"""Capture declared comparison inputs. The output is advisory, never a receipt."""

import hashlib
import json
import os
import platform
import re
import shutil
import stat
import subprocess
from datetime import datetime, timezone
from pathlib import Path

FIELDS = (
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
)
THREAD_OPTIONS = (
    "OMP_NUM_THREADS",
    "OPENBLAS_NUM_THREADS",
    "MKL_NUM_THREADS",
    "VECLIB_MAXIMUM_THREADS",
    "BLIS_NUM_THREADS",
    "OMP_DYNAMIC",
)
ENV_OPTIONS = {
    "PATH",
    "TZ",
    "LANG",
    "CI",
    "MAKEFLAGS",
    "TESTTHAT_CPUS",
    "TESTTHAT_PARALLEL",
    "PYTHONPATH",
    "PYTHONHOME",
    "VIRTUAL_ENV",
    "SOURCE_DATE_EPOCH",
    "R_DEFAULT_PACKAGES",
    "R_LIBS",
    "R_LIBS_USER",
    "R_LIBS_SITE",
    "R_PROFILE",
    "R_PROFILE_USER",
    "R_ENVIRON",
    "R_ENVIRON_USER",
}
# These can change the suite or select an external executable or fixture.
UNSUPPORTED_OVERRIDES = (
    "MEDFIT_UV",
    "MEDFIT_ROOT",
    "R_COVR",
    "FIML_ORACLE_RESULTS",
    "TESTTHAT_PARALLEL",
    "PYTHONPATH",
    "PYTHONHOME",
    "VIRTUAL_ENV",
)
R_PROBE = """
info <- sessionInfo()
packages <- installed.packages(noCache = TRUE)
fields <- intersect(colnames(packages), c("Package", "LibPath", "Version", "Built",
  "Depends", "Imports", "LinkingTo", "Suggests"))
jsonlite::write_json(list(
  version = R.version.string, platform = R.version$platform, home = R.home(),
  libraries = .libPaths(), package_index = unname(packages[, fields, drop = FALSE]),
  blas = info$BLAS, lapack = info$LAPACK, threads = Sys.getenv(c(
    "OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS",
    "VECLIB_MAXIMUM_THREADS", "BLIS_NUM_THREADS", "OMP_DYNAMIC"), unset = NA),
  uv = unname(Sys.which("uv")),
  env = as.list(Sys.getenv()[intersect(names(Sys.getenv()), c(
    commandArgs(TRUE),
    grep("^(MEDFIT_|_R_CHECK_|LC_)", names(Sys.getenv()), value = TRUE)))]),
  locale = Sys.getlocale(), rng = RNGkind(),
  startup_seed = get0(".Random.seed", envir = .GlobalEnv, inherits = FALSE),
  options = options()[intersect(names(options()), c("contrasts",
    "na.action", "warn", "error", "encoding", "digits", "OutDec",
    "testthat.progress.max_fails", "testthat.edition"))]),
  stdout(), auto_unbox = FALSE, null = "null")
"""


def call(args, cwd, env=None):
    return subprocess.run(
        args, cwd=cwd, env=env, check=True, capture_output=True, timeout=120
    ).stdout


def digest(value):
    data = json.dumps(value, sort_keys=True, ensure_ascii=True, separators=(",", ":"))
    return hashlib.sha256(data.encode()).hexdigest()


def file_id(path):
    before = path.stat()
    if not stat.S_ISREG(before.st_mode):
        raise ValueError("unsupported file type")
    with path.open("rb") as stream:
        checksum = hashlib.file_digest(stream, "sha256").hexdigest()
    after = path.stat()
    if (before.st_size, before.st_mtime_ns, before.st_ino) != (
        after.st_size,
        after.st_mtime_ns,
        after.st_ino,
    ):
        raise ValueError("file changed during capture")
    link = os.readlink(path) if path.is_symlink() else None
    return (stat.S_IMODE(after.st_mode), link, checksum)


def directory_id(root, skip_bytecode=False):
    records = []
    if not root.is_dir():
        raise ValueError("directory missing")
    for directory, subdirs, files in os.walk(root, onerror=raise_error):
        here = Path(directory)
        if skip_bytecode and "__pycache__" in subdirs:
            subdirs.remove("__pycache__")
        for name in subdirs:
            if (here / name).is_symlink():
                raise ValueError("directory symlink needs explicit coverage")
        for name in files:
            if skip_bytecode and name.endswith((".pyc", ".pyo")):
                continue
            path = here / name
            records.append((path.relative_to(root).as_posix(), file_id(path)))
    return digest(sorted(records))


def raise_error(exc):
    raise exc


def git(repo, *args):
    return call(["git", "--no-optional-locks", *args], repo)


def records(data):
    return [os.fsdecode(part) for part in data.split(b"\0") if part]


def inspect_source(repo):
    head = git(repo, "rev-parse", "HEAD").decode().strip()
    tree = git(repo, "rev-parse", "HEAD^{tree}").decode().strip()
    status = git(
        repo,
        "status",
        "--porcelain=v1",
        "-z",
        "--untracked-files=all",
        "--ignore-submodules=none",
    )
    index = records(git(repo, "ls-files", "-v", "-z"))
    hidden = any(row[0].islower() or row.startswith("S ") for row in index)
    ignored = records(
        git(repo, "ls-files", "--others", "--ignored", "--exclude-standard", "-z")
    )
    return head, tree, not status and not hidden, ignored


def ignored_id(repo, paths):
    items = []
    for name in sorted(paths):
        path = repo / name
        if path.is_symlink() or not path.is_file():
            raise ValueError("ignored input has unsupported type")
        items.append((name, file_id(path)))
    return digest(items)


def uv_probe(repo, executable):
    tag = re.search(
        r'^so_semopy_pin <- "([^"]+)"',
        (repo / "tests/sim/semopy-oracle-lib.R").read_text(),
        re.MULTILINE,
    )
    if not tag:
        raise ValueError("semopy pin not recognized")
    expr = """
import importlib.metadata as metadata
import json
from pathlib import Path
import site
import sys
sys.path.insert(0, sys.argv[1])
from merge_environment import directory_id, file_id
packages = sorted((dist.metadata["Name"], dist.version) for dist in metadata.distributions())
libraries = [directory_id(Path(p), skip_bytecode=True) for p in site.getsitepackages()]
print(json.dumps([sys.version, file_id(Path(sys.executable).resolve()), packages, libraries]))
"""
    helper_dir = str(Path(__file__).resolve().parent)
    args = [
        executable,
        "run",
        "--offline",
        "--quiet",
        "--with",
        tag[1],
        "python",
        "-I",
        "-B",
        "-c",
        expr,
        helper_dir,
    ]
    return (tag[1], json.loads(call(args, repo)))


def startup_inputs(repo, home):
    r_home = Path(home) / "etc"
    paths = [r_home / name for name in ("Renviron", "Renviron.site", "Rprofile.site")]
    paths.extend(
        base / name
        for base in (repo, Path.home())
        for name in (".Rprofile", ".Renviron")
    )
    paths.extend(
        Path(os.environ[key]).expanduser()
        for key in ("R_ENVIRON", "R_ENVIRON_USER", "R_PROFILE", "R_PROFILE_USER")
        if os.environ.get(key) and os.environ[key] != os.devnull
    )
    return [file_id(path) if path.exists() else None for path in paths]


def capture(repo):
    local_vars = git(repo, "rev-parse", "--local-env-vars").decode().splitlines()
    if any(var in os.environ for var in local_vars):
        raise ValueError("Git repository environment override")
    head, tree, clean, ignored = inspect_source(repo)
    if not clean:
        raise ValueError("dirty or incomplete worktree")
    observed = {}
    notes = []
    output = dict.fromkeys(FIELDS)

    def save(key, func):
        try:
            output[key] = digest(func())
        except (
            OSError,
            ValueError,
            TypeError,
            KeyError,
            subprocess.SubprocessError,
        ) as exc:
            notes.append(f"{key}: {type(exc).__name__}")

    included = records(git(repo, "ls-tree", "-r", "-z", "HEAD"))

    def subset(*prefixes):
        return [row for row in included if row.split("\t", 1)[1].startswith(prefixes)]

    env = os.environ.copy()
    env.update(NOT_CRAN="true")
    env.pop("CI", None)
    watched = sorted(ENV_OPTIONS.union(UNSUPPORTED_OVERRIDES))
    r = json.loads(call(["Rscript", "-e", R_PROBE, *watched], repo, env))
    r_env = r.pop("env")
    if any(
        os.environ.get(key) or any(r_env.get(key, [])) for key in UNSUPPORTED_OVERRIDES
    ):
        raise ValueError("nonstandard test or dependency configuration")
    rforge = (
        Path(os.environ.get("RFORGE_ROOT", "~/projects/dev-tools/rforge"))
        .expanduser()
        .resolve()
    )
    tools = {
        name: shutil.which(name)
        for name in (
            "R",
            "Rscript",
            "python3.12",
            "python3",
            "uv",
            "git",
            "sh",
            "make",
            "clang",
        )
    }
    if tools["uv"] and r["uv"] != [tools["uv"]]:
        raise ValueError("R and the shell resolve different uv executables")
    missing = [name for name, value in tools.items() if value is None]
    if missing:
        notes.append("toolchain executables missing: " + ", ".join(missing))

    observed["ignored_inputs"] = ignored_id(repo, ignored)
    rforge_head = git(rforge, "rev-parse", "HEAD").decode().strip()
    observed["rforge_source"] = directory_id(rforge / "lib", skip_bytecode=True)
    observed["rforge_dirty"] = bool(
        git(rforge, "status", "--porcelain=v1", "-z", "--untracked-files=all")
    )
    observed["local_r_version"] = r["version"][0]
    observed["ignored_count"] = len(ignored)
    save("files", lambda: (tree, included, observed["ignored_inputs"]))
    save("fixtures", lambda: subset("tests/", "data/", "data-raw/", "inst/"))
    save(
        "helpers",
        lambda: (
            subset("scripts/", "tests/testthat/helper", ".agents/", ".claude/"),
            rforge_head,
            observed["rforge_source"],
            observed["rforge_dirty"],
            file_id(Path(__file__)),
        ),
    )
    save(
        "dependencies",
        lambda: (
            subset("DESCRIPTION", "renv.lock"),
            r["package_index"],
            uv_probe(repo, tools["uv"]),
        ),
    )
    save("libraries", lambda: [(p, directory_id(Path(p))) for p in r["libraries"]])
    if not missing:
        save(
            "toolchain",
            lambda: (
                [(name, file_id(Path(path))) for name, path in tools.items()],
                file_id(Path(r["home"][0]) / "bin/exec/R"),
                r["version"],
                platform.python_version(),
            ),
        )
    save(
        "platform",
        lambda: (
            platform.system(),
            platform.release(),
            platform.version(),
            platform.machine(),
            r["platform"],
        ),
    )
    save(
        "blas",
        lambda: (
            [
                (field, [(path, file_id(Path(path))) for path in r[field] or []])
                for field in ("blas", "lapack")
            ],
            r["threads"],
            {key: os.environ.get(key) for key in THREAD_OPTIONS},
        ),
    )
    save(
        "options",
        lambda: (
            startup_inputs(repo, r["home"][0]),
            r["options"],
            r["locale"],
            {
                key: value
                for key, value in os.environ.items()
                if key in ENV_OPTIONS or key.startswith(("MEDFIT_", "_R_CHECK_", "LC_"))
            },
            {
                key: value
                for key, value in r_env.items()
                if key in ENV_OPTIONS or key.startswith(("MEDFIT_", "_R_CHECK_", "LC_"))
            },
            {"source_NOT_CRAN": "true", "source_CI": "cleared"},
        ),
    )
    save(
        "seed",
        lambda: (r["rng"], r["startup_seed"], subset("tests/", "R/", "scripts/")),
    )
    save(
        "workers",
        lambda: (
            "serial",
            os.environ.get("TESTTHAT_PARALLEL"),
            os.environ.get("TESTTHAT_CPUS"),
        ),
    )
    save(
        "isolation",
        lambda: (
            "detached-or-feature-clean",
            "fresh-install-library",
            "local-default-startup",
            "stock-mutable-local-libraries",
        ),
    )
    if (
        inspect_source(repo) != (head, tree, clean, ignored)
        or ignored_id(repo, ignored) != observed["ignored_inputs"]
    ):
        raise ValueError("checkout inputs changed during capture")
    if directory_id(rforge / "lib", skip_bytecode=True) != observed["rforge_source"]:
        raise ValueError("Rforge helper source changed during capture")
    return {
        "head": head,
        "tree": tree,
        "clean": clean,
        "captured_at": datetime.now(timezone.utc).isoformat(),
        "environment": output,
        "rforge_dirty": observed["rforge_dirty"],
        "unknowns": notes,
    }
