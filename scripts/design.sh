#!/usr/bin/env bash
# Puts the Plait Design library next to the app (WORK/plait-design), taken from the public PlaitOS export, and prints the
# commit it came from. Both apps link it by relative path.
#   scripts/design.sh WORK
set -euo pipefail
WORK=$(realpath -m "${1:?usage: design.sh WORK}")
DESIGN_URL=${DESIGN_URL:-https://github.com/Craterbrain/plait-os-patches.git}
rm -rf "$WORK/patches-repo" "$WORK/plait-design"
git clone -q --depth 1 "$DESIGN_URL" "$WORK/patches-repo"
cp -r "$WORK/patches-repo/apps/plait-design" "$WORK/plait-design"
git -C "$WORK/patches-repo" rev-parse HEAD
