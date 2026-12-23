# plait-app-builds

Automatic builds of two PlaitOS apps that are forks of actively maintained projects:

| App | Upstream | Fork and branch |
| --- | --- | --- |
| Plait Messages | [GrapheneOS Messaging](https://github.com/GrapheneOS/Messaging) | [Craterbrain/Messaging](https://github.com/Craterbrain/Messaging), `plaitos` |
| Plait Connect | [KDE Connect (Android)](https://github.com/KDE/kdeconnect-android) | [Craterbrain/kdeconnect-android](https://github.com/Craterbrain/kdeconnect-android), `plait` |

This repository only holds the automation. It is **not affiliated with GrapheneOS or KDE**. The apps are built from
their sources under their own licences (see each release).

## What the automation does

**Plait Messages**: every Monday (and on demand, **Actions → Build … → Run workflow**, where you can pick any upstream
branch, tag or commit):

1. Fetches upstream and the Plait branch of the fork.
2. **Rebases the Plait commits onto upstream.** If they no longer apply, it opens an issue and stops.
3. Builds the release APK (`gradlew assembleRelease`).
4. Publishes a release named `<app>-<upstream commit>-plait<commits>-<branch commit>` with the APK, `SHA256SUMS`,
   `BUILD-INFO.txt` (exactly which commits went in), the commits as `patches.tar.gz`, and the licence files.
   A build that was already published is skipped.

**Plait Connect** is different on purpose. Connect handles pairing and encryption, so its fork follows KDE's *tagged
releases* through the reviewed merge procedure in `docs/UPSTREAM-DIFF.md` of the fork, not `master`. The workflow builds the
`plait` branch exactly as it is, and a second job opens an issue when KDE tags a newer release (with the number of changed
files and the files a trial merge would conflict in). It never changes the fork.

The APK is built unsigned or debug-signed: the PlaitOS build signs it with its own key. PlaitOS takes the APK from a
release it has pinned by checksum; moving to a newer release is a deliberate change, not automatic.

Plait Connect links the shared Plait Design library by path; the build takes it from the public
[plait-os-patches](https://github.com/Craterbrain/plait-os-patches) export (`apps/plait-design`).

## Run it yourself

```sh
UPSTREAM_REF=main   scripts/messaging.sh ./out      # Plait Messages
UPSTREAM_REF=master scripts/connect.sh   ./out      # Plait Connect
```
They need git, a JDK 21 and the Android SDK (`ANDROID_HOME`; Messages also uses the NDK and CMake that Gradle names).
Exit code 10 means the Plait commits no longer apply on that upstream commit.

## Keeping the forks' branches current (optional)

Builds always rebase on the fly, so the forks' branches can stay where they are. To have a workflow push the rebased
branch back to its fork after a successful build, add a repository secret `FORK_PUSH_TOKEN`: a fine-grained personal
access token limited to the two forks with **Contents** and **Workflows** write access. (GitHub's built-in token cannot
push changes to upstream's workflow files, which a rebase can pull in.)

The system tunnels (Tailscale) are built the same way in
[plait-tunnels-builds](https://github.com/Craterbrain/plait-tunnels-builds).

## Licence

The scripts and workflows here: 0BSD (`LICENSE`).

## Preview the Messages redesign locally

The optional helper uses a sibling `plait-messaging` checkout (override with `MESSAGING_SRC`) and the six original commits and optional seventh notification-reply commit on the local `plaitos` branch. Configure `origin` for GrapheneOS/Messaging and `fork` for Craterbrain/Messaging. It does not fetch, publish or change the release branch. The weekly job continues to use the fork's published history.

```sh
git -C ../plait-messaging fetch origin main
scripts/replay-messaging.sh ../messages-review origin/main full
cd ../messages-review
git submodule update --init --recursive
PLAIT_DESIGN_SRC="$PWD/../plait-design" ./gradlew :app:testDebugUnitTest
```

Use a new directory for each comparison. All modes apply the design build setup, screen styling and local version override. Review the version code against the last released APK before shipping.

| Mode | Additional functionality |
| --- | --- |
| `style` | Upstream composer and features only |
| `sheet` | Plait attachment sheet, camera, files, location and notes |
| `no-media` | Sheet plus scheduling, without Plait GIF and sticker pickers or selfie capture |
| `no-schedule` | Sheet plus Plait media, without the scheduled-send implementation |
| `full` | All commits, including the reply action when present |

When upstream adds equivalent functionality, compare the reduced variant with full. Check the actual feature, including older data and failure cases. For scheduling, account for queued messages, existing alarms, reboot and SIM selection. Adapt the existing Plait controls to the upstream action, then remove redundant code and resources. Check screenshots and tests before promotion.

The optional reply action also follows the no-media and no-schedule modes. It requires a PlaitOS notification launch that confirms a previous app. The script checks commit subjects and order before selecting layers. Check that your local branch is current. Use `PLAIT_STACK=fork/plaitos` after fetching the fork to preview the published stack instead. Keep follow-up changes in the relevant commit or update the layer map. Resolve conflicts inside the detached worktree and continue the cherry-pick there. Save wanted changes with `git switch -c NAME` in that worktree. Remove disposable clean previews with `git worktree remove PATH` from the Messaging checkout.
