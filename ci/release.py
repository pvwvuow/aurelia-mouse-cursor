"""Build Mouse Cursor: Aurelia and upload it to CurseForge, then make the GitHub release.

Run by .github/workflows/release.yml (ci/release.yml is a copy) after the tests pass.
Everything it needs comes from MouseCursorAurelia.toc:
  ## Version:             1.0.0 = release, 1.0.0-beta = beta, 1.0.0-alpha = alpha
  ## X-Curse-Project-ID:  the CurseForge project. Without it nothing is released: the zip is
                          built (so packaging is checked) and the run ends green.
  ## Interface:           every game version to tick (120105 -> 12.1.5, 16001 -> 1.60.1, ...)
The pictures live in Textures.zip (one binary file, because the repo is edited through
GitHub's web UI); they are unpacked into the addon zip as MouseCursorAurelia/Textures/...
A version that already has a GitHub release is never uploaded again. The tag and the
GitHub release are made only after CurseForge took the file, so a failed run can simply
be run again (Actions > release > Run workflow).
Env: CF_API_KEY (secret), GH_TOKEN (github.token). --dry builds the zip and prints the plan.
"""
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
import zipfile

ADDON = "MouseCursorAurelia"
TITLE = "Mouse Cursor: Aurelia"
API = "https://wow.curseforge.com/api"
EXTRA = ["Bindings.xml", "README.md", "CHANGELOG.md", "LICENSE"]
MEDIA_ZIP = "Textures.zip"
MEDIA_DIR = "Textures/"
DRY = "--dry" in sys.argv


def die(msg):
    print("::error::" + msg)
    sys.exit(1)


def read_toc():
    meta, files = {}, []
    with open(ADDON + ".toc", encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            m = re.match(r"^##\s*([^:]+):\s*(.*)$", line)
            if m:
                meta[m.group(1).strip()] = m.group(2).strip()
            elif line and not line.startswith("#"):
                files.append(line.replace("\\", "/"))
    return meta, files


def iface_name(n):
    n = int(n)
    return "%d.%d.%d" % (n // 10000, (n // 100) % 100, n % 100)


def build_zip(version, files):
    os.makedirs("dist", exist_ok=True)
    path = "dist/%s-%s.zip" % (ADDON, version)
    count = 0
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for f in [ADDON + ".toc"] + files + EXTRA:
            if not os.path.isfile(f):
                if f in EXTRA:
                    continue
                die("%s is needed but it is not in the repo" % f)
            z.write(f, ADDON + "/" + f)
            count += 1
        if not os.path.isfile(MEDIA_ZIP):
            die("%s is missing (the pictures). Upload it to the repo." % MEDIA_ZIP)
        with zipfile.ZipFile(MEDIA_ZIP) as mz:
            bad = mz.testzip()
            if bad:
                die("%s is damaged (%s)" % (MEDIA_ZIP, bad))
            for info in mz.infolist():
                name = info.filename.replace("\\", "/")
                if info.is_dir() or not name.startswith(MEDIA_DIR) or ".." in name:
                    continue
                z.writestr(ADDON + "/" + name, mz.read(info))
                count += 1
    print("built %s (%d files, %d bytes)" % (path, count, os.path.getsize(path)))
    return path


def changelog(version):
    try:
        text = open("CHANGELOG.md", encoding="utf-8").read()
    except OSError:
        return TITLE + " " + version
    m = re.search(r"^## +" + re.escape(version) + r"\b.*?$(.*?)(?=^## |\Z)", text, re.M | re.S)
    body = m.group(1).strip() if m else ""
    return body or (TITLE + " " + version)


def release_type(version):
    v = version.lower()
    if "alpha" in v:
        return "alpha"
    if "beta" in v:
        return "beta"
    return "release"


def cf_get(path, key):
    req = urllib.request.Request(API + path, headers={"X-Api-Token": key})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        die("CurseForge GET %s -> HTTP %d %s (a bad CF_API_KEY gives 401/403)" % (path, e.code, e.read()[:300]))


def vkey(name):
    return tuple(int(x) for x in re.findall(r"\d+", name))


def pick_versions(ifaces, versions, types):
    """Every interface -> CurseForge game version ids. Exact name first; else the newest
    version with the same major.minor; Forever (1.6x) else the newest of type wow-forever."""
    slug = {t["id"]: t.get("slug", "") for t in types}
    ids, lines = [], []
    for i in ifaces:
        want = iface_name(i)
        hit = [v for v in versions if v.get("name") == want]
        how = "exact"
        if not hit:
            mm = ".".join(want.split(".")[:2]) + "."
            same = [v for v in versions if str(v.get("name", "")).startswith(mm)]
            if same:
                hit = [max(same, key=lambda v: vkey(v["name"]))]
                how = "closest"
        if not hit and want.startswith("1.6"):
            fv = [v for v in versions if slug.get(v.get("gameVersionTypeID")) == "wow-forever"]
            if fv:
                hit = [max(fv, key=lambda v: v["id"])]
                how = "newest wow-forever"
        if not hit:
            lines.append("  %s (%s): NOT on CurseForge, skipped" % (i, want))
            continue
        for v in hit:
            if v["id"] not in ids:
                ids.append(v["id"])
                lines.append("  %s -> %s [%s] id %s (%s)" % (
                    i, v.get("name"), slug.get(v.get("gameVersionTypeID"), "?"), v["id"], how))
    return ids, lines


def gh(*args):
    p = subprocess.run(["gh"] + list(args), text=True, capture_output=True)
    return p.returncode, (p.stdout or "").strip(), (p.stderr or "").strip()


def main():
    meta, files = read_toc()
    version = meta.get("Version", "")
    project = meta.get("X-Curse-Project-ID", "")
    ifaces = [x.strip() for x in meta.get("Interface", "").split(",") if x.strip()]
    if not re.match(r"^\d+\.\d+(\.\d+)?(-[A-Za-z0-9.]+)?$", version):
        die("## Version: %r is not like 1.0.0 or 1.0.0-beta" % version)
    if not ifaces or not all(x.isdigit() for x in ifaces):
        die("## Interface: %r is not a list of numbers" % meta.get("Interface"))
    print("version %s, project %s, interfaces %s" % (version, project or "(none yet)", ", ".join(ifaces)))

    repo = os.environ.get("GITHUB_REPOSITORY", "")
    if not DRY and project.isdigit():
        code, out, err = gh("release", "view", version, "--repo", repo, "--json", "tagName")
        if code == 0:
            print("version %s already has a GitHub release: nothing to do" % version)
            return

    zpath = build_zip(version, files)
    notes = changelog(version)
    rel = release_type(version)
    if DRY:
        print("release type:", rel)
        print("changelog:\n" + notes)
        return
    if not project.isdigit():
        print("::notice::Not released: the TOC has no ## X-Curse-Project-ID: yet "
              "(create the CurseForge project, then add its number). The zip was built and is fine.")
        return

    key = os.environ.get("CF_API_KEY", "")
    if not key:
        die("secret CF_API_KEY is missing (Settings > Secrets and variables > Actions)")
    versions = cf_get("/game/versions", key)
    types = cf_get("/game/version-types", key)
    ids, lines = pick_versions(ifaces, versions, types)
    print("game versions:\n" + "\n".join(lines))
    if not ids:
        die("none of the interfaces matched a CurseForge game version")

    meta_json = json.dumps({
        "changelog": notes, "changelogType": "markdown",
        "displayName": TITLE + " " + version,
        "gameVersions": ids, "releaseType": rel,
    })
    p = subprocess.run([
        "curl", "-sS", "-o", "cf.json", "-w", "%{http_code}", "-X", "POST",
        "-H", "X-Api-Token: " + key,
        "-F", "metadata=<-;type=application/json", "-F", "file=@" + zpath,
        API + "/projects/%s/upload-file" % project,
    ], input=meta_json, text=True, capture_output=True)
    code = p.stdout.strip()
    body = open("cf.json", encoding="utf-8", errors="replace").read() if os.path.exists("cf.json") else ""
    print("CurseForge upload -> HTTP %s %s %s" % (code, body[:500], p.stderr[:300]))
    if not code.startswith("2"):
        hint = {"401": "CF_API_KEY is wrong", "403": "the token's account is not an author of the project",
                "404": "project id is wrong"}.get(code, "see the answer above")
        die("CurseForge refused the file (%s)" % hint)
    print("uploaded %s as %s" % (os.path.basename(zpath), rel))

    with open("notes.md", "w", encoding="utf-8") as fh:
        fh.write(notes + "\n")
    args = ["release", "create", version, zpath, "--repo", repo, "--title", TITLE + " " + version,
            "--notes-file", "notes.md", "--target", os.environ.get("GITHUB_SHA", "main")]
    if rel != "release":
        args.append("--prerelease")
    code, out, err = gh(*args)
    print("GitHub release: %s" % (out or err))
    if code != 0:
        print("::warning::CurseForge has the file but the GitHub release failed: " + err[:300])


if __name__ == "__main__":
    main()
