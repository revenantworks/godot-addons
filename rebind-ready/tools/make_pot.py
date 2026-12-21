"""Writes addons/rebind_ready/translations/rebind_ready.pot, the template a translator starts from.

The file has the layout Godot's own POT generation writes (Project Settings > Localization > POT
Generation): a header, then one `#: res://...` line and one msgid per text. Godot's generator
finds only texts written straight into tr() calls, so this script reads the addon's scripts with
the same rule and a few more, and nothing gets left out:

- the first text in a call of tr(), tr_n(), atr(), translated() or TranslationServer.translate();
- every text on a line that ends with the comment `# i18n`, and on every line between
  `# i18n: begin` and `# i18n: end`, but for a dictionary key in brackets (`g["text"]`);
- the "label" and "group" texts of an action table (the default table of KeybindActions).

The tests folder is left out. Run it after changing a text the player reads:

    python tools/make_pot.py           writes the template
    python tools/make_pot.py --check   exits 1 when the template is out of date
"""
import argparse
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ADDON = HERE.parent / "addons" / "rebind_ready"
POT = ADDON / "translations" / "rebind_ready.pot"

TEXT = r'"((?:[^"\\\n]|\\.)*)"'
CALL = re.compile(r"(?:\btr|\btr_n|\batr|\btranslated|TranslationServer\.translate)\(\s*" + TEXT)
TABLE = re.compile(r'"(?:label|group)":\s*' + TEXT)
ANY = re.compile(TEXT)
SUBSCRIPT = re.compile(r'\[\s*"[^"]*"\s*\]')  # g["text"] is a key, not a text to show

HEADER = """# Rebind Ready: the texts a player reads, for translators.
# Copy this file to <language>.po (de.po, fr.po), fill in each msgstr, and add the .po file in
# Project Settings > Localization > Translations. Written by tools/make_pot.py.
#
#, fuzzy
msgid ""
msgstr ""
"Project-Id-Version: Rebind Ready\\n"
"MIME-Version: 1.0\\n"
"Content-Type: text/plain; charset=UTF-8\\n"
"Content-Transfer-Encoding: 8-bit\\n"
"""


def code_part(line):
    """The line without a trailing comment (a # inside a text stays)."""
    inside = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and inside:
            i += 2
            continue
        if c == '"':
            inside = not inside
        elif c == "#" and not inside:
            return line[:i]
        i += 1
    return line


def texts_of(path):
    found = []
    block = False
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped.startswith("# i18n: begin"):
            block = True
            continue
        if stripped.startswith("# i18n: end"):
            block = False
            continue
        if stripped.startswith("#"):
            continue
        code = code_part(line)
        if block or re.search(r"#\s*i18n\s*$", line):
            found += ANY.findall(SUBSCRIPT.sub("", code))
        else:
            found += CALL.findall(code) + TABLE.findall(code)
    return [t for t in found if t.strip()]


def collect():
    where = {}
    for path in sorted(ADDON.rglob("*.gd")):
        if "tests" in path.relative_to(ADDON).parts:
            continue
        res = "res://" + path.relative_to(ADDON.parents[1]).as_posix()
        for text in texts_of(path):
            where.setdefault(text, [])
            if res not in where[text]:
                where[text].append(res)
    return where


def render(where):
    out = [HEADER]
    for text in sorted(where, key=lambda t: (where[t][0], t)):
        out.append("#: " + " ".join(where[text]) + "\n" + 'msgid "' + text + '"\nmsgstr ""\n')
    return "\n".join(out)


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--check", action="store_true", help="exit 1 when the template is out of date")
    a = p.parse_args()
    text = render(collect())
    old = POT.read_text(encoding="utf-8") if POT.is_file() else ""
    if a.check:
        if old != text:
            print(f"{POT.name} is out of date: run python tools/make_pot.py")
            return 1
        print(f"{POT.name} is up to date ({text.count('msgid ') - 1} texts)")
        return 0
    POT.parent.mkdir(parents=True, exist_ok=True)
    POT.write_text(text, encoding="utf-8", newline="\n")
    print(f"wrote {POT.relative_to(HERE.parent).as_posix()} ({text.count('msgid ') - 1} texts)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
