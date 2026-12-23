#!/usr/bin/env bash
# Local preview only. Keep the weekly release workflow on its published branch.
set -euo pipefail
repo=${MESSAGING_SRC:-"$(dirname "$(realpath "$0")")/../../plait-messaging"}
usage() {
  echo "usage: replay-messaging.sh NEW_DIRECTORY [UPSTREAM_REF] [full|style|no-media|no-schedule|sheet]" >&2
  exit 2
}
(( $# >= 1 && $# <= 3 )) || usage
mode=${3:-full}
case $mode in full|style|no-media|no-schedule|sheet) ;; *) usage ;; esac
dest=$(realpath -m "$1")
cd "$repo"
[[ ! -e $dest && ! -L $dest ]] || { echo "Use a new directory" >&2; exit 1; }
target=$(git rev-parse --verify --end-of-options "${2:-origin/main}^{commit}")
tip=$(git rev-parse --verify "${PLAIT_STACK:-plaitos}^{commit}")
base=$(git merge-base origin/main "$tip")
git merge-base --is-ancestor "$base" "$target" || { echo "Target predates or diverges from the stack base" >&2; exit 1; }
mapfile -t commits < <(git rev-list --reverse "$base..$tip")
layers=(build style sheet media schedule version)
subjects=('wire shared design' 'style upstream' 'add the attachment sheet' 'add GIF and sticker' 'schedule text messages' 'set the installable release version')
# Local builds can carry the optional PlaitOS reply action after the published stack.
if (( ${#commits[@]} == 7 )); then
  layers+=(reply)
  subjects+=('offer a return after the first notification reply')
fi
[[ ${#commits[@]} == ${#layers[@]} ]] || { echo "Unexpected stack length. Review the layer map." >&2; exit 1; }
picks=()
for i in "${!commits[@]}"; do
  subject=$(git show -s --format=%s "${commits[i]}")
  [[ $subject == "Plait: ${subjects[i]}"* ]] || { echo "Unexpected layer: $subject" >&2; exit 1; }
  case "$mode:${layers[i]}" in
    style:reply|sheet:reply|style:sheet|style:media|style:schedule|sheet:media|sheet:schedule|no-media:media|no-schedule:schedule) continue ;;
  esac
  echo "${layers[i]}  $subject"
  picks+=("${commits[i]}")
done
echo "Replaying onto $target in $dest"
git worktree add -q --detach "$dest" "$target"
if ! git -C "$dest" cherry-pick "${picks[@]}"; then
  echo "Inspect git status in $dest. Resolve there and use git cherry-pick --continue, or abort there." >&2
  exit 1
fi
if [[ $target == "$base" && $mode == full ]]; then
  git -C "$dest" diff --exit-code --stat "$tip" HEAD --
fi
echo "Review only. Initialize submodules and set PLAIT_DESIGN_SRC before building. Keep wanted changes on a new branch."
