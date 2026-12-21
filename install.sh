#!/bin/sh
# Install the agent guardrails for this user, for every repo on this machine:
#   - global git hooks (core.hooksPath -> ./hooks)
#   - wt-start, wt-finish, agent-checks-bootstrap in ~/.local/bin
#   - the shared workflow block in each agent's global instructions
# Safe to run again. Undo: see README.md.
set -e
root=$(cd "$(dirname "$0")" && pwd)

chmod +x "$root"/hooks/commit-msg "$root"/hooks/pre-push "$root"/hooks/_passthrough "$root"/bin/*

current=$(git config --global core.hooksPath || true)
if [ -n "$current" ] && [ "$current" != "$root/hooks" ]; then
  echo "install: core.hooksPath is already $current; leaving it. Merge by hand." >&2
  exit 1
fi
git config --global core.hooksPath "$root/hooks"
echo "git hooks: core.hooksPath = $root/hooks"

mkdir -p "$HOME/.local/bin"
for f in "$root"/bin/*; do
  ln -sf "$f" "$HOME/.local/bin/$(basename "$f")"
done
echo "scripts:   linked into ~/.local/bin"

for f in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md" "$HOME/.gemini/config/GEMINI.md"; do
  [ -f "$f" ] || { echo "agents:    skipped $f (missing)"; continue; }
  python3 -I - "$f" "$root/agent-workflow.md" <<'PY'
import sys, re
path, block_path = sys.argv[1], sys.argv[2]
start, end = "<!-- agent-guardrails:start -->", "<!-- agent-guardrails:end -->"
block = f"{start}\n{open(block_path).read().strip()}\n{end}"
text = open(path).read()
if start in text and end in text:
    text = re.sub(re.escape(start) + r".*?" + re.escape(end), lambda m: block, text, flags=re.S)
else:
    text = text.rstrip("\n") + "\n\n" + block + "\n"
open(path, "w").write(text)
PY
  echo "agents:    workflow block in $f"
done
