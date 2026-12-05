#!/bin/sh
# Static checks, then every simulator test (tests/t*.lua) in a fake WoW environment.
# The pictures live in Textures.zip; one test reads one of them, so they are unpacked first.
set -e
changed=""

# Puts one file on the branch test-builds under the given name (a newer one of the same name replaces it).
put_on_test_builds() {
  parent=""
  if git fetch -q origin test-builds 2>/dev/null; then parent=$(git rev-parse FETCH_HEAD); fi
  export GIT_INDEX_FILE=/tmp/mca-test-builds.index
  rm -f "$GIT_INDEX_FILE"
  if [ -n "$parent" ]; then git read-tree "$parent"; else git read-tree --empty; fi
  blob=$(git hash-object -w "$1")
  git update-index --add --cacheinfo 100644 "$blob" "$2"
  tree=$(git write-tree)
  unset GIT_INDEX_FILE
  if [ -n "$parent" ]; then
    commit=$(git -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" commit-tree "$tree" -p "$parent" -m "$3")
  else
    commit=$(git -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" commit-tree "$tree" -m "$3")
  fi
  git push -q origin "$commit:refs/heads/test-builds"
}

# On a pull request the run itself is done by a second copy of this script, and what it printed is kept on the
# branch test-builds as test-log-pr<number>.txt: a test that fails can then be read without opening the run.
if [ "$GITHUB_EVENT_NAME" = "pull_request" ] && [ -z "$MCA_INNER" ]; then
  pr=$(python3 -c "import json, os; print(json.load(open(os.environ['GITHUB_EVENT_PATH']))['number'])")
  status=0
  MCA_INNER=1 sh "$0" > /tmp/mca-log.txt 2>&1 || status=$?
  cat /tmp/mca-log.txt
  put_on_test_builds /tmp/mca-log.txt "test-log-pr$pr.txt" "Test log of pull request $pr" || echo "(the log could not be saved)"
  exit $status
fi

# One time only: the files were first uploaded all in one folder. Put each where it belongs
# (and the three dot files, which the browser saved as "download").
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
  for f in cursors.png in-action.png; do if [ -f "$f" ]; then mv "$f" docs/; fi; done
  changed="Put the files in their folders (ci, tests, docs)"
fi

# A code update sent as a patch (ci/<version>.patch, with the blob ids the files must have afterwards in
# ci/<version>.ids): applied once, checked to the byte, then saved on main without the patch.
for p in ci/*.patch; do
  [ -f "$p" ] || continue
  ids="${p%.patch}.ids"
  echo "applying $p"
  sed 's/^$/ /' "$p" > /tmp/mca.patch
  git apply /tmp/mca.patch
  while read -r file want; do
    got=$(git hash-object "$file")
    if [ "$got" != "$want" ]; then echo "FAILED: $file came out as $got, not $want"; exit 1; fi
  done < "$ids"
  rm -f "$p" "$ids"
  changed="${changed:+$changed; }Apply $(basename "$p" .patch)"
done

if [ -n "$changed" ] && { [ "$GITHUB_EVENT_NAME" = "push" ] || [ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ]; }; then
  git config user.name "github-actions[bot]"
  git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  git add -A
  git commit -q -m "$changed"
  git push -q origin HEAD:main
fi

python3 ci/check.py
python3 -c "import zipfile; zipfile.ZipFile('Textures.zip').extractall('.')"
LUA=${LUA:-lua5.4}
failed=""
for t in tests/t[0-9]*.lua; do
  if $LUA "$t" > /tmp/mca-test.out 2>&1; then
    echo "ok $t"
  else
    echo "FAILED: $t"; tail -40 /tmp/mca-test.out; failed="$failed $t"
  fi
done
if [ -n "$failed" ]; then echo "tests that failed:$failed"; exit 1; fi
echo "all tests passed"

# A pull request also gets a zip to try in the game before anything is released. It is put on the branch
# test-builds as MouseCursorAurelia-<version>-pr<number>.zip (a newer build of the same pull request replaces it).
if [ "$GITHUB_EVENT_NAME" = "pull_request" ]; then
  python3 ci/release.py --dry > /tmp/mca-build.out || { cat /tmp/mca-build.out; exit 1; }
  zip=$(ls dist/*.zip | head -1)
  pr=$(python3 -c "import json, os; print(json.load(open(os.environ['GITHUB_EVENT_PATH']))['number'])")
  name="$(basename "$zip" .zip)-pr$pr.zip"
  put_on_test_builds "$zip" "$name" "Test build $name"
  echo "test build: https://github.com/$GITHUB_REPOSITORY/raw/test-builds/$name"
fi
