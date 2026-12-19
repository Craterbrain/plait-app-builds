#!/usr/bin/env bash
# Is there a KDE Connect (Android) release newer than the one the Plait branch is based on, and how would merging it go?
# The fork follows KDE's tagged releases through the reviewed merge procedure in its docs/UPSTREAM-DIFF.md, so this only reports.
#   scripts/connect-upstream-check.sh OUTFILE        writes key=value lines; exit 0 always (non-zero only on a real error)
set -euo pipefail
OUT=$(realpath -m "${1:?usage: connect-upstream-check.sh OUTFILE}")
WORK=${WORK:-$(mktemp -d)}; export GIT_TERMINAL_PROMPT=0
PLAIT_URL=${PLAIT_URL:-https://github.com/Craterbrain/kdeconnect-android.git}
PLAIT_BRANCH=${PLAIT_BRANCH:-plait}
git init -q "$WORK/c"; cd "$WORK/c"
git config user.name check; git config user.email noreply@users.noreply.github.com
git remote add upstream https://github.com/KDE/kdeconnect-android.git; git remote add plait "$PLAIT_URL"
git fetch -q --tags --filter=blob:none upstream master
git fetch -q --filter=blob:none plait "$PLAIT_BRANCH"; PLAIT=$(git rev-parse FETCH_HEAD)
BASE=$(git merge-base upstream/master "$PLAIT")
BASETAG=$(git describe --tags --abbrev=0 --match 'v[0-9]*' "$BASE" 2>/dev/null || echo "$BASE")
LATEST=$(git tag --list 'v[0-9]*' --sort=-v:refname | head -1)
{ echo "BASETAG=$BASETAG"; echo "LATEST=$LATEST"; } > "$OUT"
if [ "$LATEST" = "$BASETAG" ] || git merge-base --is-ancestor "$LATEST" "$BASE"; then
  echo "NEWER=no" >> "$OUT"; echo "Plait Connect is based on $BASETAG, KDE's newest release."; exit 0
fi
echo "NEWER=yes" >> "$OUT"
git checkout -q --detach "$PLAIT"
if git merge --no-commit --no-ff -q "$LATEST" >/dev/null 2>&1; then CONFLICTS=""; else CONFLICTS=$(git diff --name-only --diff-filter=U | tr '\n' ' '); fi
git merge --abort 2>/dev/null || true
echo "CHANGED=$(git diff --name-only "$BASETAG" "$LATEST" | wc -l)" >> "$OUT"
echo "CONFLICTS=$CONFLICTS" >> "$OUT"
cat "$OUT"
