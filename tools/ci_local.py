#!/usr/bin/env python3
"""Run what .github/workflows/pii-scan.yml runs, and Rebind Ready's own check, in one local command.

The PII scan is what CI runs on each push. Rebind Ready's check (rebind-ready/addons/rebind_ready/
tests/check.py) needs GUT 9.7.1 and Godot: GUT_DIR and GODOT_BINS name them; without them it is a
SKIP. codeql.yml is GitHub's service: not mirrored.
Usage: python tools/ci_local.py [--list] [--only GROUP ...] [--keep-going]
  --list        print the steps, run nothing
  --only        run only these groups: godot, pii, hosted
  --keep-going  run every step even after a failure (default: stop at the first)
Prints one PASS, FAIL, SKIP or WARN line per step, then a total. A SKIP is never a pass: the
total names every skipped step and why. WARN is a report-only step (continue-on-error in CI).
Exit: 0 no failure, 1 a step failed, 2 bad arguments, 3 nothing ran (all skipped). Standard library only.
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TAIL = 25
WINDOWS = os.name == "nt"
PY = sys.executable
NO_WINDOW = 0x08000000 if WINDOWS else 0  # CREATE_NO_WINDOW: no console flashes on the desktop
STATE: dict = {}


class Skip(Exception):
    """The step cannot run here; the message says why. A skip is never a pass."""


class Fail(Exception):
    """The step ran and failed; the message carries the tail of its output."""


def tail(text: str, n: int = TAIL) -> str:
    return "\n".join(text.rstrip().splitlines()[-n:])


def run(argv, cwd=None, env=None, ok=(0,), timeout=None) -> str:
    """Run argv and return its output; raise Fail with the output's tail on an unexpected exit."""
    argv = [str(a) for a in argv]
    full_env = None
    if env:
        full_env = os.environ.copy()
        full_env.update({k: str(v) for k, v in env.items()})
    try:
        proc = subprocess.run(argv, cwd=str(cwd or ROOT), env=full_env, capture_output=True,
                              text=True, encoding="utf-8", errors="replace", timeout=timeout,
                              stdin=subprocess.DEVNULL, creationflags=NO_WINDOW)
    except FileNotFoundError as exc:
        raise Fail(f"cannot start {argv[0]}: {exc}") from None
    except subprocess.TimeoutExpired:
        raise Fail(f"timed out after {timeout}s: {' '.join(argv)}") from None
    out = (proc.stdout or "") + (proc.stderr or "")
    if proc.returncode not in ok:
        raise Fail(f"exit {proc.returncode}: {' '.join(argv)}\n{tail(out)}")
    return out


def py(*args, **kw) -> str:
    return run([PY, *args], **kw)


def identities() -> str:
    out = run(["git", "log", "--format=%ae%n%ce"])
    good = re.compile(r"(@users\.noreply\.github\.com|^noreply@github\.com|^noreply@anthropic\.com)$")
    bad = {e for e in out.split() if not good.search(e)}
    if bad:
        raise Fail(f"{len(bad)} commit email(s) are not no-reply addresses (values not printed)")
    return "every commit email is no-reply"


class Step:
    def __init__(self, group: str, name: str, fn, report: bool = False):
        self.group, self.name, self.fn, self.report = group, name, fn, report


def skipped(reason: str):
    def fn():
        raise Skip(reason)
    return fn


def main(steps, argv=None) -> int:
    groups = list(dict.fromkeys(s.group for s in steps))
    ap = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--only", nargs="+", choices=groups, metavar="GROUP")
    ap.add_argument("--keep-going", action="store_true")
    try:
        a = ap.parse_args(argv)
    except SystemExit as exc:
        return 2 if exc.code else 0
    chosen = [s for s in steps if not a.only or s.group in a.only]
    if a.list:
        for s in chosen:
            print(f"{s.group:10} {s.name}{'  (report-only)' if s.report else ''}")
        return 0
    passed, skips, warns, failed = [], [], [], []
    start_all = time.monotonic()
    for s in chosen:
        label = f"{s.group}: {s.name}"
        start = time.monotonic()
        try:
            note = s.fn()
        except Skip as exc:
            skips.append(f"{label} ({exc})")
            print(f"SKIP  {label} ({exc})", flush=True)
            continue
        except Fail as exc:
            took = time.monotonic() - start
            lines = str(exc).splitlines()
            if s.report:
                warns.append(label)
                print(f"WARN  {label} (report-only, {took:.1f}s): {lines[0] if lines else ''}", flush=True)
                continue
            failed.append(label)
            print(f"FAIL  {label} ({took:.1f}s)", flush=True)
            for line in lines:
                print(f"      | {line}", flush=True)
            if not a.keep_going:
                break
            continue
        took = time.monotonic() - start
        passed.append(label)
        print(f"PASS  {label} ({took:.1f}s){': ' + note if note else ''}", flush=True)
    total = time.monotonic() - start_all
    not_run = len(chosen) - len(passed) - len(skips) - len(warns) - len(failed)
    verdict = "FAIL" if failed else ("NOT RUN" if not passed else ("PASS with skips" if skips else "PASS"))
    print(f"ci_local: {verdict}: {len(passed)} passed, {len(failed)} failed, "
          f"{len(skips)} skipped, {len(warns)} report-only warnings, {not_run} not run "
          f"({total:.0f}s)")
    for f in failed:
        print(f"  failed:  {f}")
    for s in skips:
        print(f"  skipped: {s}")
    for w in warns:
        print(f"  warning: {w}")
    return 1 if failed else (3 if not passed else 0)


RR_CHECK = ROOT / "rebind-ready" / "addons" / "rebind_ready" / "tests" / "check.py"


def rebind_ready():
    """Rebind Ready's own check (its guide, "Tests"): every test, damage, kill, lock and quit run on each
    Godot it finds. It needs GUT 9.7.1, which this repo does not carry: GUT_DIR names its addons/gut
    folder and GODOT_BINS the Godot programs. Without GUT_DIR it is a SKIP."""
    if not os.environ.get("GUT_DIR"):
        raise Skip("needs GUT 9.7.1: set GUT_DIR (and GODOT_BINS), see rebind-ready's guide")
    if not os.environ.get("GODOT_BINS"):
        raise Skip("no Godot: set GODOT_BINS")
    out = py(str(RR_CHECK), timeout=3600)
    return tail(out, 1)


STEPS = [
    Step("godot", "rebind-ready check.py", rebind_ready),
    Step("pii", "PII scan (tree and identities)", lambda: py("tools/pii_scan.py", "--tree", "--identities") and None),
    Step("hosted", "codeql (actions)", skipped("GitHub code scanning service")),
]


if __name__ == "__main__":
    sys.exit(main(STEPS))
