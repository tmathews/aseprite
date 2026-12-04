#!/usr/bin/env bash
# Merges upstream Aseprite (main) into this fork's `wayland` branches
# (aseprite, laf, clip). Used by .github/workflows/upstream-sync.yml.
#
#   upstream-sync.sh prepare   Merge upstream into sync/upstream branches
#   upstream-sync.sh promote   Fast-forward `wayland` to sync/upstream
#
# The fork pairs repositories the same way upstream does: laf is merged
# with the laf commit that upstream aseprite pins, and clip with the
# clip commit that that laf pins. Conflicts in the submodule pointers
# (ours point to our forks) are resolved to our merged commits; any
# other conflict, or a Skia version change, stops with a problem report.
#
# Environment:
#   GH_TOKEN      Token that can push to the forks (not needed with DRY_RUN)
#   FORK_OWNER    Owner of the forks (default: tmathews)
#   FORK_URL      Base URL of the forks (default: https://github.com/$FORK_OWNER)
#   UPSTREAM_URL  Base URL of upstream (default: https://github.com/aseprite)
#   BRANCH        Fork branch (default: wayland)
#   SYNC_BRANCH   Branch for the merge results (default: sync/upstream)
#   WORK          Working directory (default: a temporary directory)
#   DRY_RUN=1     Don't push anything
#   GITHUB_OUTPUT Where results are written (GitHub Actions)
set -euo pipefail

FORK_OWNER=${FORK_OWNER:-tmathews}
FORK_URL=${FORK_URL:-https://github.com/$FORK_OWNER}
UPSTREAM_URL=${UPSTREAM_URL:-https://github.com/aseprite}
BRANCH=${BRANCH:-wayland}
SYNC_BRANCH=${SYNC_BRANCH:-sync/upstream}
WORK=${WORK:-$(mktemp -d)}
DRY_RUN=${DRY_RUN:-}
GITHUB_OUTPUT=${GITHUB_OUTPUT:-/dev/null}

log() { echo "sync: $*" >&2; }

output() { echo "$1=$2" >> "$GITHUB_OUTPUT"; }

# Stops with a problem that needs a person (reported as an issue by the
# workflow).
problem() {
  log "PROBLEM: $1"
  output problem "$1"
  output changed false
  exit 0
}

fork_url() {
  if [ -n "${GH_TOKEN:-}" ] && [[ "$FORK_URL" == https://github.com/* ]]; then
    echo "https://x-access-token:${GH_TOKEN}@${FORK_URL#https://}/$1.git"
  else
    echo "$FORK_URL/$1.git"
  fi
}

clone() { # clone REPO [REF]: our fork with upstream as a remote
  local repo=$1 ref=${2:-$BRANCH}
  git clone -q --filter=blob:none --no-checkout "$(fork_url "$repo")" "$WORK/$repo"
  git -C "$WORK/$repo" checkout -q -B "$BRANCH" "origin/$ref"
  git -C "$WORK/$repo" remote add upstream "$UPSTREAM_URL/$repo.git"
  git -C "$WORK/$repo" config user.name "Upstream sync"
  git -C "$WORK/$repo" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
}

fetch_upstream() { # fetch_upstream REPO [SHA]: upstream main (and a pinned commit)
  local repo=$1 sha=${2:-}
  git -C "$WORK/$repo" fetch -q upstream main
  if [ -n "$sha" ] && ! git -C "$WORK/$repo" cat-file -e "$sha^{commit}" 2> /dev/null; then
    git -C "$WORK/$repo" fetch -q upstream "$sha"
  fi
}

gitlink() { # gitlink REPO REV PATH: commit pinned by a submodule
  git -C "$WORK/$1" rev-parse "$2:$3"
}

set_gitlink() { # set_gitlink REPO PATH SHA
  git -C "$WORK/$1" update-index --cacheinfo "160000,$3,$2"
}

# Merges REV into REPO's branch. If SUBMODULE is given, a conflict in that
# submodule pointer is resolved to SUBMODULE_SHA (our fork's commit), and
# the pointer is updated to it after the merge in any case.
merge() { # merge REPO REV LABEL [SUBMODULE SUBMODULE_SHA]
  local repo=$1 rev=$2 label=$3 sub=${4:-} subsha=${5:-}
  local dir="$WORK/$repo" short
  short=$(git -C "$dir" rev-parse --short "$rev")

  if ! git -C "$dir" merge-base --is-ancestor "$rev" HEAD; then
    log "$repo: merging upstream $label ($short)"
    if ! git -C "$dir" merge -q --no-ff --no-edit -m "Merge upstream $label ($short)" "$rev" > /dev/null 2>&1; then
      local conflicts
      conflicts=$(git -C "$dir" diff --name-only --diff-filter=U)
      if [ -n "$sub" ] && [ "$conflicts" = "$sub" ]; then
        log "$repo: resolving the $sub pointer to our $subsha"
        set_gitlink "$repo" "$sub" "$subsha"
        git -C "$dir" commit -q --no-edit
      else
        git -C "$dir" merge --abort || true
        problem "Merge conflict in $repo ($label $short): $(echo $conflicts | tr '\n' ' ')"
      fi
    fi
  else
    log "$repo: upstream $label ($short) already merged"
  fi

  if [ -n "$sub" ] && [ "$(gitlink "$repo" HEAD "$sub")" != "$subsha" ]; then
    log "$repo: updating $sub to $subsha"
    set_gitlink "$repo" "$sub" "$subsha"
    git -C "$dir" commit -q -m "Update $sub"
  fi
}

prepare() {
  log "working in $WORK"
  clone aseprite
  clone laf
  clone clip
  fetch_upstream aseprite

  # What upstream pairs together
  local up_ase up_laf up_clip
  up_ase=$(git -C "$WORK/aseprite" rev-parse upstream/main)
  up_laf=$(gitlink aseprite upstream/main laf)
  fetch_upstream laf "$up_laf"
  up_clip=$(gitlink laf "$up_laf" clip)
  fetch_upstream clip "$up_clip"
  log "upstream aseprite $up_ase pins laf $up_laf, which pins clip $up_clip"

  # A new Skia means a new Vulkan Skia build and porting: needs a person.
  local our_skia up_skia
  our_skia=$(git -C "$WORK/laf" show "HEAD:misc/skia-tag.txt" 2> /dev/null || true)
  up_skia=$(git -C "$WORK/laf" show "$up_laf:misc/skia-tag.txt" 2> /dev/null || true)
  if [ "$our_skia" != "$up_skia" ]; then
    problem "Upstream moved from Skia $our_skia to $up_skia: build a new Vulkan Skia release and port laf's Vulkan code"
  fi

  local before_ase before_laf before_clip
  before_ase=$(git -C "$WORK/aseprite" rev-parse HEAD)
  before_laf=$(git -C "$WORK/laf" rev-parse HEAD)
  before_clip=$(git -C "$WORK/clip" rev-parse HEAD)

  merge clip "$up_clip" "clip"
  local clip_head
  clip_head=$(git -C "$WORK/clip" rev-parse HEAD)

  merge laf "$up_laf" "laf" clip "$clip_head"
  local laf_head
  laf_head=$(git -C "$WORK/laf" rev-parse HEAD)

  merge aseprite "$up_ase" "main" laf "$laf_head"
  local ase_head
  ase_head=$(git -C "$WORK/aseprite" rev-parse HEAD)

  if [ "$ase_head" = "$before_ase" ] && [ "$laf_head" = "$before_laf" ] &&
     [ "$clip_head" = "$before_clip" ]; then
    log "already up to date"
    output changed false
    return
  fi

  output changed true
  output aseprite "$ase_head"
  output laf "$laf_head"
  output clip "$clip_head"
  output summary "aseprite $(git -C "$WORK/aseprite" rev-list --count --no-merges "$before_ase..$ase_head") new commits, laf $(git -C "$WORK/laf" rev-list --count --no-merges "$before_laf..$laf_head"), clip $(git -C "$WORK/clip" rev-list --count --no-merges "$before_clip..$clip_head")"

  if [ -n "$DRY_RUN" ]; then
    log "dry run: not pushing (results in $WORK)"
    return
  fi
  # Submodules first, so the aseprite sync branch can be checked out
  for repo in clip laf aseprite; do
    git -C "$WORK/$repo" push -q --force origin "HEAD:refs/heads/$SYNC_BRANCH"
  done
  log "pushed $SYNC_BRANCH to the forks"
}

# Fast-forwards `wayland` to the tested sync branches (submodules first,
# so `wayland` never pins a commit its submodule branch doesn't have).
promote() {
  for repo in clip laf aseprite; do
    git clone -q --filter=blob:none --no-checkout "$(fork_url "$repo")" "$WORK/$repo"
    local dir="$WORK/$repo"
    if ! git -C "$dir" rev-parse -q --verify "origin/$SYNC_BRANCH" > /dev/null; then
      log "$repo: no $SYNC_BRANCH, nothing to promote"
      continue
    fi
    if [ -n "$DRY_RUN" ]; then
      log "dry run: would push $repo $SYNC_BRANCH to $BRANCH"
      continue
    fi
    # Not forced: fails if someone pushed to the branch in the meantime
    # (the next sync merges both).
    git -C "$dir" push -q origin "origin/$SYNC_BRANCH:refs/heads/$BRANCH"
    git -C "$dir" push -q origin --delete "$SYNC_BRANCH"
    log "$repo: $BRANCH updated"
  done
}

case "${1:-}" in
  prepare) prepare ;;
  promote) promote ;;
  *) echo "usage: $0 prepare|promote" >&2; exit 2 ;;
esac
