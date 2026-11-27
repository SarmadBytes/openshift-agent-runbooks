#!/usr/bin/env python3
"""check_readonly.py - fail CI if a "Read-only checks" block or a script can change the cluster.

Scans:
  * every runbooks/*.md: only code blocks under the "## Read-only checks" heading
  * every scripts/*.sh: the whole file
for oc verbs that create, change or delete resources. The allow-list covers the few
exec/rsh commands that only read (etcdctl health/status/member list, nvidia-smi).

Usage: python3 tests/check_readonly.py   (exit 0 = clean, 1 = problem found)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

MUTATING = re.compile(
    r"\boc\s+("
    r"delete|patch|apply|edit|create|replace|scale|label|annotate|set|expose|"
    r"cordon|uncordon|drain|taint|debug|rsh|exec|cp|"
    r"rollout\s+(restart|undo|pause|resume)|"
    r"adm\s+(policy|drain|cordon|uncordon|taint|certificate|must-gather|groups|prune|new-project)|"
    r"adm\s+upgrade\s+--"
    r")\b"
)
SECRETS = re.compile(
    r"oc\s+get\s+secrets?\b[^\n]*-o\s*(yaml|json)\b|oc\s+extract\b|oc\s+whoami\s+-t\b|oc\s+config\s+view\s+--raw"
)
ALLOWED_EXEC = re.compile(
    r"\boc\s+(rsh|exec)\b.*\b(etcdctl\s+(endpoint\s+(health|status)|member\s+list)|nvidia-smi)\b"
)


def check_lines(name, lines):
    problems = []
    for no, line in lines:
        code = "" if line.lstrip().startswith("#") else line
        if not code.strip():
            continue
        if SECRETS.search(code):
            problems.append(f"{name}:{no}: prints secret data -> {line.strip()}")
            continue
        if MUTATING.search(code) and not ALLOWED_EXEC.search(code):
            problems.append(f"{name}:{no}: not read-only -> {line.strip()}")
    return problems


def readonly_blocks(text):
    """Yield (line_no, line) inside code fences under '## Read-only checks'."""
    in_section = in_fence = False
    for no, line in enumerate(text.splitlines(), 1):
        if line.startswith("## "):
            in_section = line.strip().lower() == "## read-only checks"
            in_fence = False
            continue
        if in_section and line.strip().startswith("```"):
            in_fence = not in_fence
            continue
        if in_section and in_fence:
            yield no, line


def main():
    problems = []
    runbooks = sorted((ROOT / "runbooks").glob("*.md"))
    scripts = sorted((ROOT / "scripts").glob("*.sh"))
    if not runbooks:
        problems.append("no runbooks found")
    for rb in runbooks:
        text = rb.read_text(encoding="utf-8")
        if "## Read-only checks" not in text:
            problems.append(f"{rb.name}: missing '## Read-only checks' section")
        problems += check_lines(rb.name, readonly_blocks(text))
    for sc in scripts:
        lines = enumerate(sc.read_text(encoding="utf-8").splitlines(), 1)
        problems += check_lines(sc.name, lines)

    if problems:
        print("Read-only check FAILED:")
        for p in problems:
            print("  " + p)
        return 1
    print(f"Read-only check OK: {len(runbooks)} runbooks, {len(scripts)} scripts")
    return 0


if __name__ == "__main__":
    sys.exit(main())
