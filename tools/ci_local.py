#!/usr/bin/env python3
"""Run what .github/workflows/ci.yml and pii-scan.yml run, in one local command.

Mirrors pixel-fx/tools/check.sh (import, headless tests, render tests) and the PII scan.
Godot: $GODOT, else ~/.local/bin/godot, else godot on PATH. The render tests open a window,
so on Windows they run only through HEADLESS_RUN (a script that runs a command on a
private desktop); without it they are a SKIP. codeql.yml is GitHub's service: not mirrored.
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
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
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


def need(tool: str) -> str:
    found = shutil.which(tool)
    if not found:
        raise Skip(f"{tool} is not installed")
    return found


def git_bash() -> str:
    """Git Bash on Windows (the bash on PATH there may be WSL's); plain bash elsewhere."""
    if not WINDOWS:
        return need("bash")
    git = shutil.which("git")
    if git:
        g = Path(git).resolve()
        for base in (g.parent.parent, g.parent.parent.parent):
            for cand in (base / "bin" / "bash.exe", base / "usr" / "bin" / "bash.exe"):
                if cand.exists():
                    return str(cand)
    raise Skip("Git Bash not found")


def bash(script: str, *args, **kw) -> str:
    return run([git_bash(), script, *args], **kw)


def venv_python(name: str, *pip_args) -> Path:
    """A cached venv holding pinned tools, rebuilt when the pins change (first run needs network)."""
    h = hashlib.sha256()
    for a in pip_args:
        h.update(str(a).encode())
        p = Path(str(a))
        if p.is_file():
            h.update(p.read_bytes())
    base = Path(os.environ.get("CI_LOCAL_VENVS") or Path(tempfile.gettempdir()) / "ci-local-venvs")
    home = base / f"{name}-{h.hexdigest()[:10]}"
    exe = home / ("Scripts/python.exe" if WINDOWS else "bin/python")
    if not (home / ".ready").exists():
        shutil.rmtree(home, ignore_errors=True)
        run([PY, "-m", "venv", home])
        run([exe, "-m", "pip", "install", "-q", "--disable-pip-version-check", *pip_args])
        (home / ".ready").write_text("ok\n")
    return exe


def venv_tool(python: Path, name: str) -> Path:
    return python.parent / (name + (".exe" if WINDOWS else ""))


def scratch(prefix: str) -> Path:
    return Path(tempfile.mkdtemp(prefix=f"ci-local-{prefix}-"))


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

PFX = ROOT / "pixel-fx"
ENGINE_ERRORS = re.compile(r"^(ERROR|SCRIPT ERROR)|Parse Error", re.M)


def godot() -> list:
    env = os.environ.get("GODOT")
    if env:
        return [env]
    shim = Path.home() / ".local" / "bin" / "godot"
    if WINDOWS and shim.is_file() and not shim.suffix:
        return [git_bash(), shim.as_posix()]
    found = shutil.which("godot")
    if found:
        return [found]
    raise Skip("no Godot: set GODOT or put godot on PATH")


def no_engine_errors(out: str, what: str):
    bad = [ln for ln in out.splitlines() if ENGINE_ERRORS.search(ln)]
    if bad:
        raise Fail(f"engine errors in {what}:\n" + "\n".join(bad[:TAIL]))


def gd_import():
    out = run([*godot(), "--headless", "--path", ".", "--import"], cwd=PFX, ok=range(256))
    no_engine_errors(out, "import")


def headless_tests():
    out = run([*godot(), "--headless", "--path", ".", "-s", "res://tests/run_tests.gd"], cwd=PFX)
    no_engine_errors(out, "headless tests")
    return tail(out, 1)


def render_tests():
    cmd = [*godot(), "--path", ".", "--rendering-driver", "opengl3", "--audio-driver", "Dummy",
           "-s", "res://tests/run_tests.gd"]
    if WINDOWS:
        hr = os.environ.get("HEADLESS_RUN")
        if not hr or not Path(hr).is_file():
            raise Skip("opens a window: set HEADLESS_RUN to run it on a private desktop")
        cmd = [PY, hr, "--", *cmd]
    elif not os.environ.get("DISPLAY"):
        cmd = [need("xvfb-run"), "-a", "-s", "-screen 0 1280x720x24", *cmd]
    out = run(cmd, cwd=PFX)
    no_engine_errors(out, "render tests")
    renderer = next((ln for ln in out.splitlines() if ln.startswith("renderer:")), "renderer: ?")
    return f"{renderer}; {tail(out, 1)}"


STEPS = [
    Step("godot", "pixel-fx import", gd_import),
    Step("godot", "pixel-fx headless tests", headless_tests),
    Step("godot", "pixel-fx render tests", render_tests),
    Step("pii", "PII scan (tree and identities)", lambda: py("tools/pii_scan.py", "--tree", "--identities") and None),
    Step("hosted", "codeql (actions)", skipped("GitHub code scanning service")),
]


if __name__ == "__main__":
    sys.exit(main(STEPS))
