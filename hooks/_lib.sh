# Shared helpers for the global git hooks and the wt-* scripts. Sourced, not run.

# Checks are on unless a repo opts out: git config hooks.agentChecks false
checks_enabled() {
  [ "$(git config --bool hooks.agentChecks 2>/dev/null)" != "false" ]
}

# The repo's own hook in .git/hooks, which the global core.hooksPath would otherwise hide.
repo_hook() {
  hook="$(git rev-parse --git-common-dir 2>/dev/null)/hooks/$1"
  [ -x "$hook" ] && printf '%s\n' "$hook"
}

# Default branch of a remote: origin/HEAD, else main, else master.
default_branch() {
  remote=${1:-origin}
  if b=$(git symbolic-ref --quiet --short "refs/remotes/$remote/HEAD" 2>/dev/null); then
    printf '%s\n' "${b#"$remote"/}"
    return 0
  fi
  for c in main master; do
    if git show-ref --verify --quiet "refs/remotes/$remote/$c"; then
      printf '%s\n' "$c"
      return 0
    fi
  done
  return 1
}
