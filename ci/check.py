"""Static checks that catch the mistakes the simulator cannot: files the TOC lists but the repo lacks,
cursor files that are not in the TOC, pictures the code points at but Textures.zip does not have."""
import glob
import os
import re
import sys
import zipfile

ADDON = "MouseCursorAurelia"
errors = []


def err(msg):
    errors.append(msg)


toc = open(ADDON + ".toc", encoding="utf-8").read()
meta = {k.strip(): v.strip() for k, v in re.findall(r"^##\s*([^:]+):\s*(.*)$", toc, re.M)}
files = [l.strip().replace("\\", "/") for l in toc.splitlines() if l.strip() and not l.startswith("#")]
for f in files + ["Bindings.xml", "README.md", "CHANGELOG.md", "LICENSE", "Textures.zip"]:
    if not os.path.isfile(f):
        err("missing file: " + f)
for f in sorted(glob.glob("*.lua")):
    if f not in files:
        err("%s is in the repo but not in %s.toc, so the game would never load it" % (f, ADDON))
ver = meta.get("Version", "")
if not re.match(r"^\d+\.\d+(\.\d+)?(-[A-Za-z0-9.]+)?$", ver):
    err("bad ## Version: %r" % ver)
core = open("Core.lua", encoding="utf-8").read() if os.path.isfile("Core.lua") else ""
m = re.search(r'^ns\.VERSION = "([^"]+)"', core, re.M)
if not m or m.group(1) != ver:
    err("Core.lua says ns.VERSION = %r but the TOC says %r" % (m.group(1) if m else None, ver))
if os.path.isfile("CHANGELOG.md") and not re.search(
        r"^## +" + re.escape(ver) + r"\b", open("CHANGELOG.md", encoding="utf-8").read(), re.M):
    err("CHANGELOG.md has no '## %s' section (it becomes the CurseForge changelog)" % ver)
for n in re.split(r"\s*,\s*", meta.get("Interface", "")):
    if not n.isdigit():
        err("bad ## Interface: entry %r" % n)
if meta.get("SavedVariables") != "AureliaCursorDB":
    err("## SavedVariables: must stay AureliaCursorDB, or every player's settings are lost")

count = 0
if os.path.isfile("Textures.zip"):
    with zipfile.ZipFile("Textures.zip") as z:
        if z.testzip():
            err("Textures.zip is damaged")
        names = {n.replace("\\", "/") for n in z.namelist()}
    count = len([n for n in names if n.startswith("Textures/") and not n.endswith("/")])
    for n in names:
        if not n.startswith("Textures/"):
            err("Textures.zip holds %s; everything in it must lie in Textures/" % n)

    def need(pic, where):
        if "Textures/" + pic not in names:
            err("%s points at %s, which Textures.zip does not have" % (where, pic))

    keys = []
    for f in files:
        if not os.path.isfile(f):
            continue
        src = open(f, encoding="utf-8").read()
        for m in re.finditer(r'fx\.new\(\s*"[A-Z]+"\s*,\s*-?\d+\s*,\s*"([A-Za-z0-9_]+)"', src):
            need(m.group(1) + ".tga", f)
        for m in re.finditer(r'\btex\s*=\s*"([A-Za-z0-9_]+)"', src):
            need(m.group(1) + ".tga", f)
        for m in re.finditer(r'TEX\s*\.\.\s*"([A-Za-z0-9_\-]+\.(?:tga|blp))"', src):
            need(m.group(1), f)
        if f.startswith("Look_"):
            m = re.search(r'\bkey\s*=\s*"([a-z]+)"', src)
            if not m:
                err("%s has no key" % f)
            else:
                keys.append(m.group(1))
                need("thumb_%s.tga" % m.group(1), f + " (its picture in the settings window)")
            if not re.search(r"^L\.parts\s*=", src, re.M):
                err("%s has no L.parts (what the player can switch off)" % f)
    if len(keys) != len(set(keys)):
        err("two cursors have the same key")
    icon = meta.get("IconTexture", "").replace("\\", "/")
    m = re.search(r"AddOns/%s/(Textures/.+)$" % ADDON, icon)
    if not m or m.group(1) not in names:
        err("## IconTexture: %r is not a picture in Textures.zip" % meta.get("IconTexture"))

if errors:
    print("\n".join("::error::" + e for e in errors))
    sys.exit(1)
print("static checks ok: version %s, %d files in the TOC, %d pictures" % (ver, len(files), count))
