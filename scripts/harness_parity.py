"""Check shared orchestrator text and pinned runtime exceptions."""

import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NAMES = ("launch", "placement", "roles", "authority", "push", "examples")
TAG = re.compile(r"^<!-- ([a-z]+):(start|end) -->$")


def split(text):
    shared, blocks = [], {}
    active = None
    for line in text.splitlines(keepends=True):
        marker = TAG.fullmatch(line.rstrip("\n"))
        if marker:
            name, kind = marker.groups()
            if kind == "start" and active is None and name not in blocks:
                active = name
                blocks[name] = []
                shared.append(line)
            elif kind == "end" and active == name:
                active = None
            else:
                raise ValueError("nested or mismatched marker")
        elif (
            line.startswith("description:")
            and not active
            and "description" not in blocks
        ):
            blocks["description"] = [line]
        elif "<!--" in line:
            raise ValueError("unrecognized marker")
        else:
            (blocks[active] if active else shared).append(line)
    if active or tuple(blocks) != ("description", *NAMES):
        raise ValueError("missing or unexpected runtime block")
    return shared, {
        k: hashlib.sha256("".join(v).encode()).hexdigest() for k, v in blocks.items()
    }


def check(texts, pins):
    shared = None
    for runtime, text in texts.items():
        common, actual = split(text)
        if actual != pins[runtime]:
            raise ValueError(f"{runtime} runtime exception changed")
        if shared is not None and shared != common:
            raise ValueError("shared orchestrator policy differs")
        shared = common


if __name__ == "__main__":
    texts = {
        d: (ROOT / d / "skills/medfit-orchestrator/SKILL.md").read_text()
        for d in (".agents", ".claude")
    }
    pins = json.loads((ROOT / "scripts/harness-pins.json").read_text())
    check(texts, pins)
    for old, new in [
        ("Default to manual", "Default to auto"),
        ("<!-- push:start -->", "<!-- push:end -->"),
        ("<!-- roles:start -->", "<!-- new:start -->"),
        ("<!-- placement:start -->", ""),
        ("<!-- launch:start -->", "<!-- launch:start -->\nchanged"),
    ]:
        mutant = texts[".agents"].replace(old, new)
        try:
            check({**texts, ".agents": mutant}, pins)
        except ValueError:
            continue
        raise SystemExit(f"missed planted drift at {old}")
    print("Harness parity and drift fixtures passed")
