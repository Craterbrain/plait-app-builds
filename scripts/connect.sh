#!/usr/bin/env bash
# Plait Connect: builds the plait branch of Craterbrain/kdeconnect-android exactly as it is (no rebase: the fork follows KDE's
# tagged releases through the reviewed merge procedure in its docs/UPSTREAM-DIFF.md; see connect-upstream-check.sh).
# The app links the shared Plait Design library by path (../plait-design), taken from the public PlaitOS export.
#   scripts/connect.sh OUTDIR       (needs a JDK 21 and the Android SDK; ANDROID_HOME)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(realpath -m "${1:?usage: connect.sh OUTDIR}"); WORK=${WORK:-$(mktemp -d)}
mkdir -p "$OUT"
UPSTREAM_URL=https://github.com/KDE/kdeconnect-android.git UPSTREAM_MAIN=master \
PLAIT_URL=https://github.com/Craterbrain/kdeconnect-android.git PLAIT_BRANCH="${PLAIT_BRANCH:-plait}" NO_REBASE=1 "$HERE/rebase.sh" "$WORK"
. "$WORK/state.env"
# Plait Design, next to the app: includeBuild("../plait-design")
DESIGN_URL=${DESIGN_URL:-https://github.com/Craterbrain/plait-os-patches.git}
git clone -q --depth 1 "$DESIGN_URL" "$WORK/patches-repo"
cp -r "$WORK/patches-repo/apps/plait-design" "$WORK/plait-design"
DESIGN_COMMIT=$(git -C "$WORK/patches-repo" rev-parse HEAD)
cd "$WORK/src"
./gradlew -q --no-daemon assembleRelease
APK=$(python3 - build/outputs/apk/release <<'PY'
import json, sys
from pathlib import Path
d = Path(sys.argv[1]); m = json.loads((d / "output-metadata.json").read_text())
assert len(m["elements"]) == 1, "expected one release APK"
print(d / m["elements"][0]["outputFile"])
PY
)
cp "$APK" "$OUT/PlaitConnect.apk"
mkdir -p "$OUT/patches"; git format-patch -q -N -o "$OUT/patches" "$UP..HEAD"
"$ANDROID_HOME"/build-tools/*/aapt2 dump badging "$OUT/PlaitConnect.apk" | sed -n 's/^package: name=.\([^ ]*\). versionCode=.\([0-9]*\). versionName=.\([^ ]*\)..*/package \1 versionCode \2 versionName \3/p' > "$OUT/package.txt" || true
{
  echo "KDE Connect (Android) base:   $UP ($(git describe --tags --always "$UP" 2>/dev/null))"
  echo "Plait branch:                 plait at $PLAIT (commits: $N, based on $BASE)"
    echo "Plait Design from:            Craterbrain/plait-os-patches@$DESIGN_COMMIT"
  echo; cat "$OUT/package.txt"; echo; echo "Patches:"; git log --format='  %h %s' "$UP..HEAD"
} > "$OUT/BUILD-INFO.txt"
( cd "$OUT" && sha256sum PlaitConnect.apk > SHA256SUMS && cat SHA256SUMS )
cp COPYING "$OUT/COPYING" 2>/dev/null || true
printf 'UP=%s\nPLAIT=%s\nREBASED=%s\nPATCHES=%s\nDESIGN=%s\n' "$UP" "$PLAIT" "$REBASED" "$N" "$DESIGN_COMMIT" > "$OUT/build.env"
