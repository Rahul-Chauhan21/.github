#!/bin/sh
# Tests for wt-finish and the git hooks. Uses throwaway repos, a temporary global
# git config and a stand-in for gh, so it never touches real repos or the network.
#   test/run.sh
root=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d "${TMPDIR:-/tmp}/guardrails.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "${T:?}"' EXIT

# Run from a git hook, git would point these at the real repo.
unset $(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name test
git config --global user.email test@example.invalid
git config --global core.hooksPath "$root/hooks"

# Stand-in for gh: GH_HEADS holds the head commits of merged PRs; GH_EXIT its exit code.
mkdir "$T/bin"
cat > "$T/bin/gh" <<'GH'
#!/bin/sh
[ "${GH_EXIT:-0}" = 0 ] || exit "$GH_EXIT"
case "$*" in
  *length*) set -- $GH_HEADS; echo $# ;;
  *) for h in $GH_HEADS; do echo "$h"; done ;;
esac
GH
chmod +x "$T/bin/gh"
PATH="$T/bin:$PATH"
export GH_HEADS='' GH_EXIT=0

git init -q --bare -b main "$T/remote.git"
git clone -q "$T/remote.git" "$T/main" 2>/dev/null
cd "$T/main" || exit 1
git checkout -q -B main
git commit -q --allow-empty -m "chore: init"
git push -q origin main
git remote set-head origin main

pass=0; fail=0
ok()  { pass=$((pass + 1)); echo "ok    $1"; }
bad() { fail=$((fail + 1)); echo "FAIL  $1"; }
check() { name=$1; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }

tree()   { git worktree add -q -b "$1" "$T/$2" origin/main; }
commit() { git -C "$T/$1" commit -q --allow-empty -m "$2"; }
head_of() { git -C "$T/$1" rev-parse HEAD; }
finish() { "$root/bin/wt-finish" "$1" >"$T/out" 2>&1; }
kept()   { [ -d "$T/$2" ] && git show-ref --verify --quiet "refs/heads/$1"; }
gone()   { [ ! -d "$T/$2" ] && ! git show-ref --verify --quiet "refs/heads/$1"; }
listed() { "$root/bin/wt-finish" --stale | grep -q "  $1  "; }
not()    { ! "$@"; }

# --- wt-finish ---
tree feat/done done; commit done "feat: a"; GH_HEADS=$(head_of done)
check "stale lists a merged PR" listed feat/done
finish "$T/done"; check "merged PR: removed" gone feat/done done

tree feat/late late; commit late "feat: a"; GH_HEADS=$(head_of late); commit late "feat: after merge"
check "stale skips commits newer than the PR" not listed feat/late
finish "$T/late"; check "commits newer than the PR: kept" kept feat/late late

tree feat/behind behind; commit behind "feat: a"; commit behind "feat: b"; GH_HEADS=$(head_of behind)
git -C "$T/behind" reset -q --hard HEAD~1
finish "$T/behind"; check "local copy behind the merged PR: removed" gone feat/behind behind

tree feat/reused reused; commit reused "feat: new work"; GH_HEADS=$(git commit-tree -m "feat: old" "HEAD^{tree}")
finish "$T/reused"; check "branch name reused after an old PR: kept" kept feat/reused reused

GH_HEADS=0123456789012345678901234567890123456789
tree feat/unknown unknown; commit unknown "feat: a"
finish "$T/unknown"; check "PR head commit not available: kept" kept feat/unknown unknown

GH_HEADS=''
tree feat/fresh fresh
check "stale skips a new worktree with no PR" not listed feat/fresh
finish "$T/fresh"; check "new worktree with no PR: kept" kept feat/fresh fresh

git commit -q --allow-empty -m "chore: more"; git push -q origin main
git -C "$T/fresh" merge -q --ff-only origin/main
check "stale skips a new worktree that only pulled" not listed feat/fresh
tree docs/direct direct; commit direct "docs: a"; git -C "$T/direct" push -q origin HEAD:main
finish "$T/direct"; check "pushed straight to main, no PR: removed" gone docs/direct direct

GH_EXIT=1
check "gh failing: stale skips a new worktree" not listed feat/fresh
tree feat/nogh nogh; commit nogh "feat: a"
finish "$T/nogh"; check "gh failing, unmerged: kept" kept feat/nogh nogh
git -C "$T/nogh" push -q origin HEAD:main
finish "$T/nogh"; check "gh failing, already in main: removed" gone feat/nogh nogh
GH_EXIT=0

tree feat/dirty dirty; commit dirty "feat: a"; GH_HEADS=$(head_of dirty); echo x > "$T/dirty/x"
finish "$T/dirty"; check "uncommitted file: kept" kept feat/dirty dirty

tree feat/rel rel; commit rel "feat: a"; GH_HEADS=$(head_of rel); mkdir "$T/rel/sub"
cd "$T" && finish rel/sub; cd "$T/main" || exit 1
check "relative subfolder path: removed" gone feat/rel rel

# --- hooks: the repo's own hooks still run ---
hook() { printf '#!/bin/sh\n%s\n' "$2" > ".git/hooks/$1"; chmod +x ".git/hooks/$1"; }
quiet() { "$@" >/dev/null 2>&1; }

check "no repo hooks: commit works" quiet git commit --allow-empty -m "chore: a"
hook pre-commit 'exit 1'
check "failing pre-commit blocks the commit" not quiet git commit --allow-empty -m "chore: b"
git worktree add -q -b feat/hooks "$T/hooks" origin/main
check "failing pre-commit blocks in a worktree" not quiet git -C "$T/hooks" commit --allow-empty -m "chore: b"
git config hooks.agentChecks false
check "opting out keeps the repo's own hooks" not quiet git commit --allow-empty -m "whatever"
git config --unset hooks.agentChecks
rm .git/hooks/pre-commit
hook post-checkout 'echo "$3" > "$(git rev-parse --git-common-dir)/ran"'
git checkout -q -b feat/args
check "post-checkout runs with its arguments" test "$(cat .git/ran 2>/dev/null)" = 1
hook commit-msg 'exit 1'
check "failing repo commit-msg blocks" not quiet git commit --allow-empty -m "chore: c"
rm .git/hooks/commit-msg
check "bad subject is rejected" not quiet git commit --allow-empty -m "Bad subject"

check "no hook is a symlink" test -z "$(find "$root/hooks" -type l)"
check "every hook is executable" test -z "$(find "$root/hooks" -type f ! -name '_*' ! -perm -u+x)"

echo; echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
