# Keeping the fork up to date with upstream

The `wayland` branches of tmathews/aseprite, laf and clip follow
upstream Aseprite's **`main`** branch (stable releases, not `beta`)
by **merging** it: users can always `git pull`, and every aseprite
commit keeps pointing to laf/clip commits that exist.

For a clean view of the fork's changes:

* All changes as one diff: `git diff upstream/main...wayland` (three
  dots: since the common ancestor, so merges don't show).
* The fork's own commits: `git log --no-merges upstream/main..wayland`.
* A linear series on top of today's upstream: `git rebase upstream/main`
  on a copy of the branch.

## What runs automatically

[`.github/workflows/upstream-sync.yml`](../../.github/workflows/upstream-sync.yml)
runs every day (and from the Actions tab, "Upstream sync" > "Run
workflow"). The logic is in
[`.github/scripts/upstream-sync.sh`](../../.github/scripts/upstream-sync.sh):

1. Find what upstream pairs together: upstream aseprite `main`, the laf
   commit it pins, and the clip commit that laf pins.
2. Merge them into our clip, laf and aseprite (in that order). A
   conflict in a submodule pointer (ours point to our forks) is
   resolved to our merged commit; the pointers are updated anyway.
3. Push the results to `sync/upstream` branches in the three forks and
   run the normal CI on them (Wayland with and without Vulkan Skia,
   the headless GUI tests, the X11 compile).
4. If CI passes, fast-forward the three `wayland` branches and delete
   `sync/upstream`. Workflows added by upstream are disabled (only
   ours run in the forks).

It stops and opens (or comments on) an issue labeled `upstream-sync`
when:

* a merge has a real conflict (both sides changed the same code),
* upstream moved to another Skia version (needs a new Vulkan Skia
  release from tmathews/skia and porting laf's Vulkan code),
* the merged code doesn't build or the tests fail,
* `wayland` moved while the sync ran (the next run merges both).

Nothing reaches `wayland` until the tests pass.

## Setup: the SYNC_TOKEN secret

The workflow pushes to three repositories, which the default
`GITHUB_TOKEN` can't do, so it needs a token:

1. On GitHub: Settings > Developer settings > Personal access tokens >
   **Fine-grained tokens** > Generate new token.
2. Resource owner: `tmathews`. Repository access: **Only select
   repositories**: `aseprite`, `laf`, `clip`.
3. Repository permissions:
   * **Contents**: Read and write (push the merges)
   * **Workflows**: Read and write (merges can include upstream changes
     to `.github/workflows`)
   * **Actions**: Read and write (disable workflows added by upstream)
4. Pick an expiration and put a reminder in your calendar to renew it
   (when it expires, the sync fails with an issue).
5. Save it as a secret of tmathews/aseprite:

   ```sh
   gh secret set SYNC_TOKEN --repo tmathews/aseprite
   ```

   (it asks you to paste the token).

## Fixing a stuck sync by hand

See what the sync would do, without pushing anything:

```sh
DRY_RUN=1 .github/scripts/upstream-sync.sh prepare
```

Then merge by hand in a full checkout of the fork (laf first if laf has
the conflict):

```sh
cd aseprite && git checkout wayland && git pull --recurse-submodules
git fetch upstream

# laf: merge the laf commit that upstream aseprite pins
cd laf
git fetch upstream
git merge "$(git -C .. rev-parse upstream/main:laf)"   # resolve, commit
git push origin wayland
cd ..

# aseprite
git merge upstream/main          # resolve conflicts
git add laf                      # our laf (the one checked out in laf/)
git commit
tests/wayland/run.sh -a build/bin/aseprite   # after building
git push origin wayland
```

Then close the `upstream-sync` issue; the next run continues from
there.
