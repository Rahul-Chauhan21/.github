## Workflow (every repo)

1. Start new work with `wt-start <branch>`: it fetches and branches from the latest default branch. Before a PR, rebase on `origin/<default>`.
2. Before saying "done" or "fixed", see it running (device, emulator or browser screenshot). End with `Evidence: device | build | source` and the path; if you did not see it run, say "not seen running".
3. Before `gh pr create`, review the diff (`/code-review`, or a reviewer sub-agent) and fix what it finds.
4. Fill the PR template lines `Evidence:`, `Base:`, `Review:`, `Decisions:`. A CI check fails the PR if one is empty.
5. After the PR merges, run `wt-finish` in its worktree; `wt-finish --stale` lists leftovers.

Git hooks reject a commit subject that is not `type(scope): lowercase subject`, a push of a branch that is behind the default branch, and any rewrite of the default branch. Fix the cause; never use `--no-verify`.
