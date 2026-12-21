# .github: shared PR template and agent guardrails

This repository holds checks that apply to every repository of this account, whichever coding agent (Claude, Codex, Gemini) does the work.

| Piece | What it does | Where it applies |
|---|---|---|
| `PULL_REQUEST_TEMPLATE.md` | Adds `Evidence:`, `Base:`, `Review:` and `Decisions:` lines to every new PR | Every repo of this account without its own template |
| `.github/workflows/pr-fields.yml` | Reusable check that fails a PR when one of those lines is empty | Repos that call it (see below) |
| `hooks/commit-msg` | Rejects a subject that is not `type(scope): lowercase subject` | Every repo on a machine that ran `install.sh` |
| `hooks/pre-push` | Rejects pushing a branch that is behind the default branch, and any rewrite of the default branch | Every repo on a machine that ran `install.sh` |
| `bin/wt-start`, `bin/wt-finish` | Start a worktree from the fresh default branch; remove it and its branch once all its commits are in a merged PR | Any repo |
| `agent-workflow.md` | The same short workflow block for each agent's global instructions | Claude, Codex, Gemini |

## Install on a machine

```bash
./install.sh
```

## Turn on the PR check in a repo

Run this inside the repo, then commit the new file:

```bash
agent-checks-bootstrap --scope
```

`--scope` also makes the commit hook require a scope in that repo.

## Per-repo switches

```bash
git config hooks.agentChecks false   # turn both hooks off in this repo
git config hooks.requireScope true   # require type(scope): in this repo
```

A repo's own hooks in `.git/hooks` still run: `commit-msg` and `pre-push` before the global check, the others through `hooks/_passthrough`. Not passed through: `push-to-checkout`, `proc-receive`, `reference-transaction` and `post-index-change`.

## Test

```bash
test/run.sh
```

## Undo

```bash
git config --global --unset core.hooksPath
rm ~/.local/bin/wt-start ~/.local/bin/wt-finish ~/.local/bin/agent-checks-bootstrap
```

Then delete the `agent-guardrails` block from `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and `~/.gemini/config/GEMINI.md`.
