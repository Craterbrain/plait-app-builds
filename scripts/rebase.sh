#!/usr/bin/env bash
# Rebases a fork's Plait branch onto an upstream commit and leaves the result checked out in WORK/src.
#
#   UPSTREAM_URL=... UPSTREAM_MAIN=main PLAIT_URL=... PLAIT_BRANCH=plaitos [UPSTREAM_REF=main] scripts/rebase.sh WORK
#
# NO_REBASE=1 checks the branch out as it is (UP is then its base). Writes WORK/state.env (UP, PLAIT, BASE, N, REBASED) for the caller. The Plait commits are the ones upstream's main
# does not have. Exit codes: 0 done; 10 the commits no longer apply on that upstream commit (nothing is left checked out).
set -euo pipefail
: "${UPSTREAM_URL:?}" "${UPSTREAM_MAIN:?}" "${PLAIT_URL:?}" "${PLAIT_BRANCH:?}"
UPSTREAM_REF=${UPSTREAM_REF:-$UPSTREAM_MAIN}
WORK=$(realpath -m "${1:?usage: rebase.sh WORK}")
export GIT_TERMINAL_PROMPT=0
mkdir -p "$WORK/src"; cd "$WORK/src"
git init -q
git config user.name "plait-app-builds"; git config user.email "noreply@users.noreply.github.com"
git remote add upstream "$UPSTREAM_URL"; git remote add plait "$PLAIT_URL"
git fetch -q --filter=blob:none upstream "$UPSTREAM_MAIN";  UPMAIN=$(git rev-parse FETCH_HEAD)
git fetch -q --filter=blob:none upstream "$UPSTREAM_REF";   UP=$(git rev-parse FETCH_HEAD)
git fetch -q --filter=blob:none plait "$PLAIT_BRANCH";      PLAIT=$(git rev-parse FETCH_HEAD)
BASE=$(git merge-base "$UPMAIN" "$PLAIT")
N=$(git rev-list --count "$BASE..$PLAIT")
[ "$N" -gt 0 ] || { echo "no Plait commits on $PLAIT_BRANCH" >&2; exit 1; }
echo "upstream $UPSTREAM_REF = ${UP:0:12}; Plait branch ${PLAIT:0:12} is $N commit(s) on ${BASE:0:12}"
git checkout -q -b build "$PLAIT"
if [ "${NO_REBASE:-0}" = 1 ]; then      # build the branch exactly as it is
  printf 'UP=%s\nPLAIT=%s\nBASE=%s\nN=%s\nREBASED=%s\n' "$BASE" "$PLAIT" "$BASE" "$N" "$PLAIT" > "$WORK/state.env"
  exit 0
fi
if ! git rebase -q --onto "$UP" "$BASE" build >/dev/null 2>&1; then
  echo "Rebase stopped on: $(git diff --name-only --diff-filter=U | tr '\n' ' ')" >&2
  git rebase --abort || true
  echo "The Plait commits do not apply on upstream ${UP:0:12} ($UPSTREAM_REF)." >&2
  exit 10
fi
printf 'UP=%s\nPLAIT=%s\nBASE=%s\nN=%s\nREBASED=%s\n' "$UP" "$PLAIT" "$BASE" "$N" "$(git rev-parse HEAD)" > "$WORK/state.env"
