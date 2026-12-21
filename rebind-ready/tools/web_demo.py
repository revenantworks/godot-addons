#!/usr/bin/env python3
"""Build the demo for the browser and test it in headless Chromium.

Usage: python tools/web_demo.py build|test|all [--godot EXE] [--out DIR] [--keep-shots]
  build  export the demo scene with the "Web" preset (nothreads) to the build folder:
         <repo>/builds/rebind-ready-web inside a bigger repo, else the temp folder;
         never inside the asset folder, so a build can never ship in the package
  test   serve the build on 127.0.0.1 for the test only, open it in headless
         Chromium and drive it with keys, a scripted gamepad and touches
  all    build, then test
Exit: 0 pass, 1 a check failed, 2 bad arguments, 3 skipped (no Godot, no web
export templates, no Python Playwright or no Chromium). A skip is never a pass.

The gamepad is a page script: navigator.getGamepads() returns a fake standard
pad and a gamepadconnected event announces it, the way a browser does. That
proves Godot's web gamepad path and the addon; it does not prove a real pad's
driver or the browser's own button mapping. Touches are real touch events
(Chromium DevTools protocol), so the browser's own mouse-from-touch events run too.
Needs Godot 4.3+ with its web export templates, and `pip install playwright`
with Chromium already installed. Standard library apart from Playwright.
"""
from __future__ import annotations

import argparse
import functools
import http.server
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent  # the asset's project folder


def default_out() -> Path:
    """Where the build goes: never inside the asset folder, so it can never ship in the package.

    Inside a bigger git repo: <repo>/builds/rebind-ready-web (git ignores builds/). Otherwise
    (the asset's own repo, or no git): the system temp folder."""
    try:
        top = subprocess.run(["git", "rev-parse", "--show-toplevel"], cwd=HERE, capture_output=True,
                             text=True, timeout=30, stdin=subprocess.DEVNULL,
                             creationflags=0x08000000 if os.name == "nt" else 0).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        top = ""
    if top and Path(top).resolve() != HERE:
        return Path(top).resolve() / "builds" / "rebind-ready-web"
    return Path(tempfile.gettempdir()) / "rebind-ready-web"


OUT = default_out()
SHOTS = OUT.parent / "rebind-ready-web-shots"
PRESET = "Web"
TEMPLATE = "web_nothreads_release.zip"
NO_WINDOW = 0x08000000 if os.name == "nt" else 0
VIEW = {"width": 1066, "height": 600}  # the demo's drawn-for size on a touch screen; with a mouse too, one window pixel is one CSS pixel here
CHROMIUM_ARGS = ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
                 "--ignore-gpu-blocklist"]
PAD = """
(() => {
  const button = () => ({pressed: false, touched: false, value: 0});
  const pad = {id: "Xbox 360 Controller (XInput STANDARD GAMEPAD)", index: 0, connected: true,
    mapping: "standard", timestamp: 0, axes: [0, 0, 0, 0],
    buttons: Array.from({length: 17}, button), vibrationActuator: null};
  let on = false;
  navigator.getGamepads = () => [on ? pad : null, null, null, null];
  window.__pad = {
    connect() { on = true; const e = new Event("gamepadconnected"); e.gamepad = pad;
      window.dispatchEvent(e); },
    button(i, v) { pad.buttons[i] = {pressed: v > 0.5, touched: v > 0, value: v};
      pad.timestamp = performance.now(); },
    axis(i, v) { pad.axes[i] = v; pad.timestamp = performance.now(); },
  };
})();
"""


class Skip(Exception):
    pass


class Check:
    """Collects PASS and FAIL lines; any FAIL fails the run."""

    def __init__(self) -> None:
        self.failed: list[str] = []
        self.passed = 0

    def ok(self, cond: bool, what: str, detail: str = "") -> bool:
        if cond:
            self.passed += 1
            print(f"PASS  {what}", flush=True)
        else:
            self.failed.append(what)
            print(f"FAIL  {what}{': ' + detail if detail else ''}", flush=True)
        return cond


def godot_exe(given: str | None) -> str:
    exe = given or os.environ.get("GODOT") or shutil.which("godot")
    if not exe:
        raise Skip("Godot is not on PATH (set GODOT or pass --godot)")
    return exe


def run(argv: list[str], timeout: int = 600) -> str:
    proc = subprocess.run([str(a) for a in argv], cwd=HERE, capture_output=True, text=True,
                          encoding="utf-8", errors="replace", timeout=timeout,
                          stdin=subprocess.DEVNULL, creationflags=NO_WINDOW)
    out = (proc.stdout or "") + (proc.stderr or "")
    if proc.returncode != 0:
        raise RuntimeError(f"exit {proc.returncode}: {' '.join(map(str, argv))}\n"
                           + "\n".join(out.splitlines()[-20:]))
    return out


def templates_dir(version: str) -> Path:
    """Where Godot keeps the export templates for this version, per OS."""
    name = ".".join(version.strip().split(".")[:4])  # 4.7.2.stable
    m = re.match(r"(\d+)\.(\d+)\.(\d+)\.", name + ".")
    if not m:  # a x.y release has no patch number: 4.5.stable
        name = ".".join(version.strip().split(".")[:3])
    if os.name == "nt":
        base = Path(os.environ.get("APPDATA", "")) / "Godot"
    elif sys.platform == "darwin":
        base = Path.home() / "Library" / "Application Support" / "Godot"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share") / "godot"
    return base / "export_templates" / name


def size_of(folder: Path) -> int:
    return sum(p.stat().st_size for p in folder.rglob("*") if p.is_file())


def build(godot: str | None) -> None:
    exe = godot_exe(godot)
    version = run([exe, "--version"], timeout=120).strip().splitlines()[-1]
    tdir = templates_dir(version)
    if not (tdir / TEMPLATE).is_file():
        raise Skip(f"no web export templates for Godot {version} ({TEMPLATE} not in the "
                   "templates folder; install them from the editor's Export window)")
    run([exe, "--headless", "--import", "--path", "."])
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    run([exe, "--headless", "--path", ".", "--export-release", PRESET, str(OUT / "index.html")])
    missing = [n for n in ("index.html", "index.js", "index.wasm", "index.pck") if not (OUT / n).is_file()]
    if missing:
        raise RuntimeError(f"the export is missing {', '.join(missing)}")
    print(f"built {OUT} with Godot {version}, nothreads, {size_of(OUT) / 1e6:.1f} MB "
          f"({(OUT / 'index.wasm').stat().st_size / 1e6:.1f} MB wasm, "
          f"{(OUT / 'index.pck').stat().st_size / 1e3:.0f} KB pck)", flush=True)


class Quiet(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map,
                      ".wasm": "application/wasm", ".pck": "application/octet-stream",
                      ".js": "text/javascript"}

    def log_message(self, *args) -> None:  # no request log in the test output
        pass


def serve() -> tuple[http.server.ThreadingHTTPServer, str]:
    handler = functools.partial(Quiet, directory=str(OUT))
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd, f"http://127.0.0.1:{httpd.server_address[1]}/index.html"


def state(page) -> dict:
    return page.evaluate("window.rebindReadyDemo || null") or {}


def wait_for(page, js: str, ms: int = 8000) -> bool:
    try:
        page.wait_for_function(js, timeout=ms)
        return True
    except Exception:
        return False


def open_demo(browser, url: str, touch: bool = False, pad: bool = False):
    ctx = browser.new_context(viewport=VIEW, has_touch=touch, device_scale_factor=1)
    if pad:
        ctx.add_init_script(PAD)
    page = ctx.new_page()
    errors: list[str] = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    for attempt in range(3):  # Windows can refuse a socket for a moment (ERR_NO_BUFFER_SPACE)
        try:
            page.goto(url)
            break
        except Exception as e:
            if attempt == 2 or "ERR_NO_BUFFER_SPACE" not in str(e):
                raise
            page.wait_for_timeout(1000)
    if not wait_for(page, "window.rebindReadyDemo && window.rebindReadyDemo.hint", 90000):
        raise RuntimeError("the demo never reported in (window.rebindReadyDemo); page errors: "
                           + "; ".join(errors[:3]))
    page.evaluate("document.querySelector('canvas') && document.querySelector('canvas').focus()")
    return ctx, page, errors


def moved_right(page, x0: float) -> str:
    return f"window.rebindReadyDemo.x > {x0 + 8}"


def keyboard(browser, url: str, c: Check) -> None:
    ctx, page, errors = open_demo(browser, url)
    s = state(page)
    c.ok(s.get("kind") == "keyboard", "keyboard: the demo starts on keyboard and mouse", str(s.get("kind")))
    c.ok("Jump: Space" in s.get("hint", ""), "keyboard: the hint shows the key prompts", s.get("hint", ""))
    c.ok(not s.get("touch_controls"), "keyboard: no touch controls without a touch screen")
    x0 = s.get("x", 0.0)
    page.keyboard.down("KeyD")
    c.ok(wait_for(page, moved_right(page, x0)), "keyboard: holding D moves the square right")
    page.keyboard.up("KeyD")
    page.keyboard.press("Space")
    c.ok(wait_for(page, "window.rebindReadyDemo.hopping", 3000), "keyboard: Space makes the square hop")
    page.keyboard.press("Escape")
    c.ok(wait_for(page, "window.rebindReadyDemo.controls_open", 3000), "keyboard: Esc opens the Controls screen")
    page.keyboard.press("Escape")
    c.ok(wait_for(page, "!window.rebindReadyDemo.controls_open", 3000), "keyboard: Esc closes it again")
    c.ok(not errors, "keyboard: no page errors", "; ".join(errors[:3]))
    shot(page, "keyboard")
    ctx.close()


def gamepad(browser, url: str, c: Check) -> None:
    ctx, page, errors = open_demo(browser, url, pad=True)
    hint_keys = state(page).get("hint", "")
    page.evaluate("window.__pad.connect()")
    c.ok(wait_for(page, "window.rebindReadyDemo.pads >= 1"), "pad: Godot sees the connected pad")
    page.evaluate("window.__pad.button(0, 1)")
    c.ok(wait_for(page, "window.rebindReadyDemo.kind === 'pad'"), "pad: a button press switches to the pad",
         str(state(page).get("kind")))
    c.ok(wait_for(page, "window.rebindReadyDemo.hopping", 3000), "pad: the A button (0) makes the square hop")
    page.evaluate("window.__pad.button(0, 0)")
    s = state(page)
    c.ok("xbox" in s.get("device", "").lower(), "pad: the device line names an Xbox pad", s.get("device", ""))
    c.ok(wait_for(page, f"window.rebindReadyDemo.hint !== {hint_keys!r}"), "pad: the hint switches to pad prompts",
         state(page).get("hint", ""))
    x0 = state(page).get("x", 0.0)
    page.evaluate("window.__pad.axis(0, 1)")
    c.ok(wait_for(page, moved_right(page, x0)), "pad: the left stick moves the square right")
    page.evaluate("window.__pad.axis(0, 0)")
    page.evaluate("window.__pad.button(9, 1)")
    c.ok(wait_for(page, "window.rebindReadyDemo.controls_open", 3000), "pad: Start (9) opens the Controls screen")
    page.evaluate("window.__pad.button(9, 0)")
    c.ok(not errors, "pad: no page errors", "; ".join(errors[:3]))
    shot(page, "pad")
    ctx.close()


def touch(browser, url: str, c: Check) -> None:
    ctx, page, errors = open_demo(browser, url, touch=True)
    cdp = ctx.new_cdp_session(page)

    def finger(kind: str, x: float = 0, y: float = 0) -> None:
        points = [] if kind == "touchEnd" else [{"x": x, "y": y, "id": 1}]
        cdp.send("Input.dispatchTouchEvent", {"type": kind, "touchPoints": points})

    def tap(x: float, y: float, hold: float = 0.15) -> None:
        finger("touchStart", x, y)
        time.sleep(hold)  # a finger rests on the glass for a few frames
        finger("touchEnd")

    c.ok(bool(state(page).get("touch_controls")), "touch: a touch screen shows the touch controls from the start")
    tap(VIEW["width"] / 2, 120)
    c.ok(wait_for(page, "window.rebindReadyDemo.kind === 'touch' && window.rebindReadyDemo.touch_controls"),
         "touch: a touch switches to the touch screen and shows the touch controls", str(state(page).get("kind")))
    page.wait_for_timeout(600)
    s = state(page)
    c.ok(s.get("kind") == "touch", "touch: the browser's mouse-from-touch events do not switch back to mouse",
         str(s.get("kind")))
    c.ok(s.get("device") == "Touch screen", "touch: the device line reads Touch screen", s.get("device", ""))
    spots = s.get("touch_at", {})
    if not c.ok(all(k in spots for k in ("stick", "jump", "interact", "pause")),
                "touch: the probe reports where the touch controls are", str(spots)):
        ctx.close()
        return
    sx, sy = spots["stick"]
    x0 = s.get("x", 0.0)
    finger("touchStart", sx, sy)
    finger("touchMove", sx + 30, sy)
    finger("touchMove", sx + 60, sy)
    c.ok(wait_for(page, moved_right(page, x0)), "touch: dragging the stick right moves the square right")
    finger("touchEnd")
    color = state(page).get("color")
    tap(*spots["interact"])
    c.ok(wait_for(page, f"window.rebindReadyDemo.color !== {color!r}", 3000),
         "touch: the Interact button recolours the square")
    tap(*spots["jump"])
    c.ok(wait_for(page, "window.rebindReadyDemo.hopping", 3000), "touch: the Jump button makes the square hop")
    shot(page, "touch")
    tap(*spots["pause"])
    c.ok(wait_for(page, "window.rebindReadyDemo.controls_open", 3000), "touch: the Pause button opens the Controls screen")
    c.ok(not errors, "touch: no page errors", "; ".join(errors[:3]))
    ctx.close()


SHOOT = {"on": False}


def shot(page, name: str) -> None:
    if SHOOT["on"]:
        SHOTS.mkdir(parents=True, exist_ok=True)
        page.screenshot(path=str(SHOTS / f"{name}.png"))


def test() -> int:
    if not (OUT / "index.html").is_file():
        raise Skip(f"no build in {OUT} (run: python tools/web_demo.py build)")
    try:
        from playwright.sync_api import Error as PlaywrightError
        from playwright.sync_api import sync_playwright
    except ImportError:
        raise Skip("Python Playwright is not installed") from None
    c = Check()
    httpd, url = serve()
    try:
        with sync_playwright() as p:
            try:
                browser = p.chromium.launch(headless=True, args=CHROMIUM_ARGS)
            except PlaywrightError as exc:
                if "Executable doesn't exist" in str(exc):
                    raise Skip("Playwright's Chromium is not installed") from None
                raise
            try:
                for scenario in (keyboard, gamepad, touch):
                    try:
                        scenario(browser, url, c)
                    except Exception as exc:  # one broken scenario still lets the others run
                        c.ok(False, f"{scenario.__name__}: the scenario ran", str(exc).splitlines()[0])
            finally:
                browser.close()
    finally:
        httpd.shutdown()
    print(f"web_demo: {'FAIL' if c.failed else 'PASS'}: {c.passed} passed, {len(c.failed)} failed", flush=True)
    return 1 if c.failed else 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    ap.add_argument("mode", choices=["build", "test", "all"])
    ap.add_argument("--godot", help="the Godot executable (default: $GODOT, then godot on PATH)")
    ap.add_argument("--out", help="the build folder (default: <repo>/builds/rebind-ready-web, or the temp folder)")
    ap.add_argument("--keep-shots", action="store_true", help="save a screenshot per scenario beside the build")
    try:
        a = ap.parse_args(argv)
    except SystemExit as exc:
        return 2 if exc.code else 0
    global OUT, SHOTS
    if a.out:
        OUT = Path(a.out).resolve()
        SHOTS = OUT.parent / f"{OUT.name}-shots"
    if OUT == HERE or HERE in OUT.parents:
        print("FAIL  web demo: --out must be outside the asset folder (a build there would ship)", flush=True)
        return 2
    SHOOT["on"] = a.keep_shots
    try:
        if a.mode in ("build", "all"):
            build(a.godot)
        if a.mode in ("test", "all"):
            return test()
        return 0
    except Skip as exc:
        print(f"SKIP  web demo: {exc}", flush=True)
        return 3
    except (RuntimeError, subprocess.TimeoutExpired) as exc:
        print(f"FAIL  web demo: {exc}", flush=True)
        return 1


if __name__ == "__main__":
    sys.exit(main())
