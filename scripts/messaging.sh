#!/usr/bin/env bash
# Plait Messages: rebases the plaitos branch of Craterbrain/Messaging onto GrapheneOS Messaging and builds the release APK.
#   UPSTREAM_REF=main scripts/messaging.sh OUTDIR       (needs a JDK 21 and the Android SDK; ANDROID_HOME)
# Exit code 10: the Plait commits no longer apply.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(realpath -m "${1:?usage: messaging.sh OUTDIR}"); WORK=${WORK:-$(mktemp -d)}
mkdir -p "$OUT"
UPSTREAM_URL=https://github.com/GrapheneOS/Messaging.git UPSTREAM_MAIN=main \
PLAIT_URL=https://github.com/Craterbrain/Messaging.git PLAIT_BRANCH="${PLAIT_BRANCH:-plaitos}" "$HERE/rebase.sh" "$WORK"
. "$WORK/state.env"
# Plait Design, next to the app (lib/plait-design reads ../plait-design/design/src/main)
DESIGN_COMMIT=$("$HERE/design.sh" "$WORK")
cd "$WORK/src"
git submodule update -q --init --recursive --depth 1       # giflib and the vcard library
./gradlew -q --no-daemon :app:assembleRelease
APK=$(python3 - app/build/outputs/apk/release <<'PY'
import json, sys
from pathlib import Path
d = Path(sys.argv[1]); m = json.loads((d / "output-metadata.json").read_text())
assert len(m["elements"]) == 1, "expected one release APK"
print(d / m["elements"][0]["outputFile"])
PY
)
cp "$APK" "$OUT/PlaitMessaging.apk"
mkdir -p "$OUT/patches"; git format-patch -q -N -o "$OUT/patches" "$UP..HEAD"
"$(ls -d "$ANDROID_HOME"/build-tools/*/aapt2 | sort -V | tail -1)" dump badging "$OUT/PlaitMessaging.apk" | sed -n 's/^package: name=.\([^ ]*\). versionCode=.\([0-9]*\). versionName=.\([^ ]*\)..*/package \1 versionCode \2 versionName \3/p' > "$OUT/package.txt" || true
{
  echo "GrapheneOS Messaging commit: $UP"
  echo "Plait branch:                plaitos at $PLAIT (commits: $N, based on $BASE)"
  echo "Rebased commit:              $REBASED"
  echo "Plait Design from:           Craterbrain/plait-os-patches@$DESIGN_COMMIT"
  echo; cat "$OUT/package.txt"; echo; echo "Patches:"; git log --format='  %h %s' "$UP..HEAD"
} > "$OUT/BUILD-INFO.txt"
( cd "$OUT" && sha256sum PlaitMessaging.apk > SHA256SUMS && cat SHA256SUMS )
cp LICENSE* "$OUT/" 2>/dev/null || true
printf 'UP=%s\nPLAIT=%s\nREBASED=%s\nPATCHES=%s\n' "$UP" "$PLAIT" "$REBASED" "$N" > "$OUT/build.env"
