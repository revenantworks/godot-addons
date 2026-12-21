"""Runs every check of this addon on each Godot version it supports. One command:

    python check.py --godot <folder or Godot program> --gut <folder of addons/gut>

Give --godot once per engine, or name them all in the environment variable
GODOT_BINS (parted like PATH). GUT_DIR stands in for --gut. Needs Python 3.10
and GUT 9.7.1. Nothing is downloaded and no window opens. GUT 9.7.1 prints
SCRIPT ERROR lines of its own on Godot 4.5 and 4.6; --gut-patch (or GUT_PATCH)
names a folder of patched GUT files copied over it, and in the source repo the
release tool's patch is used without asking.

For each version it makes an empty project of its own in a temporary folder,
with its own user:// folder, and then runs:

  tests    every test script, with the exact number of scripts and tests
  damage   a saved file cut at every byte, and with every single bit flipped
  kill     a game that saves all the time, ended by the system 200 times
  lock     a file another program holds open while the game starts (Windows)
  quit     a change the file refused, and a player who closes the screen and quits
  strict   every script the addon ships compiles with addon warnings on
           (debug/gdscript/warnings/exclude_addons=false), and again with the
           addon in a folder outside res://addons/

A version it did not find is named, and the run then fails unless
--allow-missing is given. With --against <an older addon folder> it also takes
that version's damage and kill numbers, and proves that the two read each
other's files.
"""
import argparse
import concurrent.futures
import ctypes
import json
import os
import pathlib
import random
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = pathlib.Path(__file__).resolve().parent
ADDON = HERE.parent
# In the source repo, the same GUT patch release.ps1 uses; a shipped copy has none and needs --gut-patch.
REPO_PATCH = (HERE.parents[5] if len(HERE.parents) > 5 else HERE) / "build/tools/release/gut-older"
VERSIONS = ["4.5", "4.6", "4.7", "4.8"]
# Checked too when one is found, never missed when not: a Godot still in release candidates.
SOON: list[str] = []
PARTS = ["tests", "damage", "kill", "lock", "quit", "strict"]
# The totals a run must reach, never less and never more. A new test changes them here.
SCRIPTS, TESTS = 46, 911
MARKERS = re.compile(r"SCRIPT ERROR|Parse Error|Compile Error|Failed to load script")
NO_WINDOW = 0x08000000 if os.name == "nt" else 0


class Failed(Exception):
    pass


def engines(places):
    """{"4.7": (full version, program)} for every Godot program at `places`."""
    found = {}
    for place in places:
        p = pathlib.Path(place)
        if p.is_dir():
            programs = [f for f in sorted(p.glob("*")) + sorted(p.glob("*/*"))
                        if f.is_file() and re.match(r"godot_v4[^/]*(\.exe|x86_64|universal)$", f.name, re.I)]
            programs = [f for f in programs if "console" not in f.name.lower()]
        else:
            programs = [p] if p.is_file() else []
        for program in programs:
            out = subprocess.run([str(program), "--version"], capture_output=True, text=True,
                                 timeout=60, creationflags=NO_WINDOW).stdout.strip()
            m = re.match(r"(\d+\.\d+)(\.\d+)?", out)
            if m:
                found.setdefault(m.group(1), (m.group(0), str(program)))
    return found


class Project:
    """An empty Godot project with one copy of an addon in it."""

    def __init__(self, program, work, addon, gut=None, gut_patch=None, place="addons", settings="", skip=()):
        self.program, self.work = program, work
        self.dir = work / "project"
        shutil.copytree(addon, self.dir / place / addon.name,
                        ignore=shutil.ignore_patterns("__pycache__", ".godot", *skip))
        if gut:
            shutil.copytree(gut, self.dir / "addons" / "gut", ignore=shutil.ignore_patterns(".git"))
            if gut_patch:
                # GUT 9.7.1 names classes Godot 4.5 and 4.6 lack; the patched files look them up at run time.
                shutil.copytree(gut_patch, self.dir / "addons" / "gut", dirs_exist_ok=True)
        shutil.copy(HERE / "check_process.gd", self.dir / "check_process.gd")
        shutil.copy(HERE / "check_strict.gd", self.dir / "check_strict.gd")
        (self.dir / "project.godot").write_text(
            'config_version=5\n\n[application]\n\nconfig/name="keybind check"\n\n'
            '[rendering]\n\nrenderer/rendering_method="gl_compatibility"\n' + settings, encoding="utf-8")
        home = work / "home"
        home.mkdir()
        self.env = dict(os.environ, APPDATA=str(home), LOCALAPPDATA=str(home), XDG_DATA_HOME=str(home),
                        XDG_CONFIG_HOME=str(home), XDG_CACHE_HOME=str(home))
        self.run("import", "--import")

    def args(self, *more):
        return [self.program, "--headless", "--path", str(self.dir), *more]

    def run(self, name, *more, timeout=900):
        """Runs the engine once, keeps its whole output in <name>.log, returns it."""
        log = self.work / (name + ".log")
        with open(log, "w", encoding="utf-8") as f:
            r = subprocess.run(self.args(*more), stdout=f, stderr=subprocess.STDOUT, env=self.env,
                               timeout=timeout, creationflags=NO_WINDOW)
        text = log.read_text(encoding="utf-8", errors="replace")
        bad = MARKERS.search(text)
        if bad:
            raise Failed(f"{name}: '{bad.group(0)}' in {log}")
        self.code = r.returncode
        return text

    def process(self, name, mode, *args):
        """Runs check_process.gd in `mode`; returns the value of its RESULT line."""
        text = self.run(name, "-s", "check_process.gd", "--", mode, *[str(a).replace("\\", "/") for a in args])
        return result_of(text, name)

    def start(self, mode, *args):
        return subprocess.Popen(
            self.args("-s", "check_process.gd", "--", mode, *[str(a).replace("\\", "/") for a in args]),
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=self.env, text=True,
            encoding="utf-8", errors="replace", creationflags=NO_WINDOW)


def result_of(text, name):
    for line in text.splitlines():
        if line.startswith("RESULT "):
            return json.loads(line[7:])
    raise Failed(f"{name}: the engine printed no result")


def tests(project, only=None):
    """The GUT run. The numbers must be the ones named at the top of this file."""
    folder = f"res://addons/{ADDON.name}/tests"
    more = [f"-gtest={folder}/{only}", "-gexit", "-glog=1"] if only else [f"-gconfig={folder}/gutconfig.json"]
    text = re.sub(r"\x1b\[[0-9;]*m", "", project.run("tests", "-s", "addons/gut/gut_cmdln.gd", *more))

    def number(label):
        m = re.search(rf"^\s*{label}\s+(\d+)", text, re.M)
        return int(m.group(1)) if m else 0
    scripts, ran, passed = number("Scripts"), number("Tests"), number("Passing Tests")
    if only:
        fails = [l.strip() for l in text.splitlines() if re.search(r"^\s*(- test_|\* test_|\[Failed\])", l)]
        print("\n".join(fails))
    if not only and (scripts, ran) != (SCRIPTS, TESTS):
        raise Failed(f"tests: {scripts} scripts and {ran} tests ran, expected {SCRIPTS} and {TESTS}")
    if passed != ran or ran == 0 or project.code != 0:
        raise Failed(f"tests: {passed} of {ran} passed, see {project.work / 'tests.log'}")
    return f"{scripts} scripts, {ran} tests, 0 failed"


def damage(project, judge=True):
    """Every cut and every flipped bit: the last good keys load, or the player is told."""
    r = project.process("damage", "damage", fresh(project, "damage"))
    said = []
    for case in r:
        if judge and (case["silent_keys"] or case["silent_settings"] or case["lost_with_backup"]):
            raise Failed(f"damage: {case}")
        said.append(f"{case['name']}: {case['cases']} cases, {case['silent_keys']} keys and "
                    f"{case['silent_settings']} settings changed without a word")
    return "; ".join(said)


def kill(project, times, judge=True):
    """Ends a saving game `times` times by its process id, then loads what is left."""
    root = fresh(project, "kills")
    random.seed(11)
    waits = [random.uniform(0.01, 0.15) for _ in range(times)]

    restarts = []

    def once(i, again=True):
        folder = root / f"{i:04d}"
        folder.mkdir(exist_ok=True)
        p = project.start("write", folder / "k.cfg")
        ready = False
        for line in p.stdout:
            if "READY" in line:
                ready = True
                break
        if ready:
            time.sleep(waits[i])
            p.kill()
        p.wait()
        p.stdout.close()
        if not ready:
            # The engine ended before its first save (seen once on Godot 4.8-rc3): no save
            # was cut, so this case is started once more and named in the result.
            if not again or any(folder.iterdir()):
                raise Failed(f"kill: case {i:04d}: the engine ended before it was ready (exit {p.returncode})")
            restarts.append(f"{i:04d} (exit {p.returncode})")
            once(i, again=False)
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        list(pool.map(once, range(times)))
    r = project.process("kill", "tally", root)
    if judge and r.get("kept", 0) + r.get("kept with a warning", 0) != times:
        raise Failed(f"kill: {r} of {times}")
    started_again = f"; started again before any save: {', '.join(restarts)}" if restarts else ""
    return f"{times} kills: " + ", ".join(f"{n} {what}" for what, n in r.items()) + started_again


def lock(project, judge=True):
    """Another program holds the file with no sharing while the game loads, then lets go."""
    if os.name != "nt":
        return "not run (Windows only)"
    path = fresh(project, "lock") / "k.cfg"
    project.process("lock-put", "put", path, "{}")
    before = path.read_bytes()
    k = ctypes.windll.kernel32
    k.CreateFileW.restype = ctypes.c_void_p
    k.CloseHandle.argtypes = [ctypes.c_void_p]
    handle = k.CreateFileW(str(path), 0x80000000, 0, None, 3, 0, None)
    p = project.start("locked", path)
    text = ""
    untouched = False  # stays False when the game never got to its first save
    for line in p.stdout:
        text += line
        if "WAITING" in line:  # the first save was tried; the file must be as it was
            k.CloseHandle(handle)
            handle = None
            untouched = path.exists() and path.read_bytes() == before
            (path.parent / "go").write_text("go")
    p.wait()
    if handle:
        k.CloseHandle(handle)
    r = result_of(text, "lock")
    want = {"told": True, "refused": True, "kept": True, "new_key": True, "bad_files": 0}
    if judge and (r != want or not untouched):
        raise Failed(f"lock: {r}, file untouched while locked: {untouched}")
    return f"told {r['told']}, refused {r['refused']}, old keys kept {r['kept']}, new key saved {r['new_key']}"


def quitting(project):
    """The save was refused, the screen is freed, and the game quits before the next try is due."""
    path = fresh(project, "quit") / "k.cfg"
    script = f"addons/{ADDON.name}/tests/check_quit.gd"
    r = result_of(project.run("quit", "-s", script, "--", str(path).replace("\\", "/")), "quit")
    in_file = "key:-:71" in path.read_text(encoding="utf-8")
    if r != {"refused": True, "screen_gone": True, "saved_before_the_quit": False} or not in_file:
        raise Failed(f"quit: {r}, the change is in the file after the quit: {in_file}")
    shown = project.process("quit-show", "show", path)
    if shown["warnings"]:
        raise Failed(f"quit: the next start says {shown['warnings']}")
    return "the change went into the file at the quit"


def strict(work, program):
    """Every script the zip ships compiles with addon warnings on, and in a folder outside res://addons/."""
    said, failed = [], []
    for name, place in (("warnings on", "addons"), ("moved", "lib")):
        folder = work / f"strict-{place}"
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir()
        try:
            project = Project(program, folder, ADDON, place=place, skip=("tests",),
                              settings="\n[debug]\n\ngdscript/warnings/exclude_addons=false\n")
            r = result_of(project.run("strict", "-s", "check_strict.gd", "--", f"res://{place}/{ADDON.name}"),
                          "strict")
            if r["bad"] or r["scripts"] == 0 or project.code != 0:
                raise Failed(f"{r}, see {folder / 'strict.log'}")
            said.append(f"{name}: {r['scripts']} scripts compile")
        except Failed as e:
            failed.append(f"{name}: {e}")
    if failed:
        raise Failed("strict, " + "; ".join(failed))
    return "; ".join(said)


def both_ways(new, old):
    """The older version's file loads here as it was, and it reads ours and skips what it does not know."""
    folder = fresh(new, "both_ways")
    keys = {"move_left": ["key:-:74"], "jump": ["key:-:73", "joy:-:0"]}
    old.process("old-put", "put", folder / "old.cfg", json.dumps(keys))
    r = new.process("new-show", "show", folder / "old.cfg")
    if r["warnings"] or r["bindings"] != {"move_left": ["key:-:74"], "move_right": ["key:-:68"],
                                          "jump": ["key:-:73", "joy:-:0"]}:
        raise Failed(f"both ways: the older file reads as {r}")
    keys["jump"] = ["modL:-:4194325", "key:-:73"]
    keys["move_right"] = ["mod:-:4194326"]
    new.process("new-put", "put", folder / "new.cfg", json.dumps(keys))
    r = old.process("old-show", "show", folder / "new.cfg")
    if r["warnings"] or r["settings"] != {"volume": 0.5} or r["bindings"] != {
            "move_left": ["key:-:74"], "move_right": ["key:-:68"], "jump": ["key:-:73"]}:
        raise Failed(f"both ways: the older version reads our file as {r}")
    old.process("old-setting", "setting", folder / "new.cfg")
    r = new.process("new-after-old", "show", folder / "new.cfg")
    if len(r["warnings"]) != 1 or r["bindings"]["jump"] != keys["jump"] or r["settings"].get("volume") != 0.25:
        raise Failed(f"both ways: after the older version changed a setting, our file reads as {r}")
    return "each reads the other's file"


def fresh(project, name):
    folder = project.work / name
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir()
    return folder


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", action="append", default=[], help="a Godot program, or a folder with one")
    ap.add_argument("--gut", default=os.environ.get("GUT_DIR", ""), help="the folder addons/gut of GUT 9.7.1")
    ap.add_argument("--gut-patch", default=os.environ.get("GUT_PATCH", "" if not REPO_PATCH.is_dir() else str(REPO_PATCH)),
                    help="a folder of GUT files copied over --gut (GUT 9.7.1 on Godot 4.5 and 4.6)")
    ap.add_argument("--version", action="append", choices=VERSIONS + SOON, help="only this version")
    ap.add_argument("--only", choices=PARTS, action="append", help="only this part")
    ap.add_argument("--file", help="only this test script, with the names of its failed tests")
    ap.add_argument("--kills", type=int, default=200)
    ap.add_argument("--against", help="an older version's addon folder to compare with")
    ap.add_argument("--allow-missing", action="store_true")
    ap.add_argument("--work", help="the folder for projects and logs (default: a temporary one)")
    a = ap.parse_args()
    if not (pathlib.Path(a.gut) / "gut_cmdln.gd").is_file():
        print("GUT not found: name its folder with --gut or GUT_DIR")
        return 2
    if a.gut_patch and not pathlib.Path(a.gut_patch).is_dir():
        print(f"GUT patch not found: {a.gut_patch}")
        return 2
    found = engines(a.godot + [p for p in os.environ.get("GODOT_BINS", "").split(os.pathsep) if p])
    parts = a.only or (["tests"] if a.file else PARTS)
    work = pathlib.Path(a.work or tempfile.mkdtemp(prefix="keybind-check-"))
    print("Logs:", work)
    bad = 0
    for version in a.version or VERSIONS + [v for v in SOON if v in found]:
        if version not in found:
            print(f"Godot {version}: NOT FOUND, so not checked")
            bad += not a.allow_missing
            continue
        full, program = found[version]
        folder = work / version
        shutil.rmtree(folder, ignore_errors=True)
        (folder / "here").mkdir(parents=True)
        try:
            here = Project(program, folder / "here", ADDON, pathlib.Path(a.gut),
                           pathlib.Path(a.gut_patch) if a.gut_patch else None)
            old = None
            if a.against:
                (folder / "older").mkdir()
                old = Project(program, folder / "older", pathlib.Path(a.against).resolve())
        except Failed as e:
            print(f"Godot {full}: FAILED {e}")
            bad += 1
            continue
        steps = {"tests": lambda: tests(here, a.file), "damage": lambda: damage(here),
                 "kill": lambda: kill(here, a.kills), "lock": lambda: lock(here),
                 "quit": lambda: quitting(here), "strict": lambda: strict(folder, program)}
        steps = {k: v for k, v in steps.items() if k in parts}
        if old:
            steps["both ways"] = lambda: both_ways(here, old)
            if "damage" in parts:
                steps["older version, damage"] = lambda: damage(old, judge=False)
            if "kill" in parts:
                steps["older version, kill"] = lambda: kill(old, a.kills, judge=False)
            if "lock" in parts:
                steps["older version, lock"] = lambda: lock(old, judge=False)
        for name, step in steps.items():
            try:
                print(f"Godot {full} {name}: ok, {step()}" if "older" not in name else f"Godot {full} {name}: {step()}",
                      flush=True)
            except (Failed, subprocess.TimeoutExpired) as e:
                print(f"Godot {full} {name}: FAILED {e}", flush=True)
                bad += 1
    print("ALL GOOD" if not bad else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
