#!/bin/sh
# Static checks, then every simulator test (tests/t*.lua) in a fake WoW environment.
# The pictures live in Textures.zip; one test reads one of them, so they are unpacked first.
set -e

# One time only: the files were first uploaded all in one folder. Put each where it belongs
# (and the three dot files, which the browser saved as "download"), then save that on main.
# Runs on a push and on "Run workflow" (a release that already exists is never made twice).
if [ -f check.py ] && [ ! -f ci/check.py ]; then
  echo "tidy: moving the uploaded files into ci/, tests/ and docs/"
  mkdir -p ci tests docs
  mv check.py release.py ci/
  [ -f release.yml ] && mv release.yml ci/release.yml
  rm -f "release (1).yml" test.sh
  [ -f download ] && mv download .gitattributes
  [ -f "download (2)" ] && mv "download (2)" .gitignore
  [ -f "download (3)" ] && mv "download (3)" .pkgmeta
  mv env.lua envkinds.lua envui.lua fontw.lua tests/
  for f in t[0-9]*.lua; do mv "$f" tests/; done
  mv banner.png icon.png settings.png settings-retail.png settings-parts.png curseforge.md docs/
  for f in cursors.png in-action.png; do [ -f "$f" ] && mv "$f" docs/; done
  if [ "$GITHUB_EVENT_NAME" = "push" ] || [ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ]; then
    git config user.name "github-actions[bot]"
    git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
    git add -A
    git commit -q -m "Put the files in their folders (ci, tests, docs)"
    git push -q origin HEAD:main
  fi
fi

python3 ci/check.py
python3 -c "import zipfile; zipfile.ZipFile('Textures.zip').extractall('.')"
LUA=${LUA:-lua5.4}
for t in tests/t[0-9]*.lua; do
  if ! $LUA "$t" > /tmp/mca-test.out 2>&1; then
    echo "FAILED: $t"; tail -25 /tmp/mca-test.out; exit 1
  fi
  echo "ok $t"
done
echo "all tests passed"
