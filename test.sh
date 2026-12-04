#!/bin/sh
# Static checks, then every simulator test (tests/t*.lua) in a fake WoW environment.
# The pictures live in Textures.zip; one test reads one of them, so they are unpacked first.
set -e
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
