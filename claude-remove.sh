#!/usr/bin/env bash
# claude-remove.sh - sign out of Claude Code, remove it completely, and remove any GitHub token used to clone.
# Run before any participant data is collected. Steps from https://code.claude.com/docs/en/setup.md
# (Uninstall) and /authentication.md (credentials in ~/.claude/.credentials.json on Linux). UNTESTED.
set -uo pipefail   # no -e: every step runs, failures are counted and reported at the end
fail=0; say() { printf '%s %s\n' "$(date '+%T')" "$*"; }; bad() { say "FAIL: $*"; fail=$((fail+1)); }
[[ $EUID -ne 0 ]] || { echo "Run as the user who installed Claude Code, not root." >&2; exit 1; }
BIN=$HOME/.local/bin/claude

# 1. Sign out while the binary still exists (revokes this login).
if [[ -x $BIN ]]; then "$BIN" auth logout && say "signed out" || bad "'claude auth logout' failed (continuing: credentials are deleted below)"
else say "no claude binary: skipping sign-out"; fi

# 2. Stop Remote Control and any other claude process of this user (they keep the binary open).
if pgrep -u "$USER" -f '(^|/)claude( |$)|\.local/share/claude/' >/dev/null; then
  pgrep -u "$USER" -af '(^|/)claude( |$)|\.local/share/claude/'
  pkill -TERM -u "$USER" -f '(^|/)claude( |$)|\.local/share/claude/'; sleep 3
  pkill -KILL -u "$USER" -f '(^|/)claude( |$)|\.local/share/claude/' 2>/dev/null
fi
pgrep -u "$USER" -f '(^|/)claude( |$)|\.local/share/claude/' >/dev/null && bad "claude processes still running" || say "no claude processes"

# 3. Remove binary, versions, credentials, settings and state.
for p in "$BIN" "$HOME/.local/share/claude" "$HOME/.claude" "$HOME/.claude.json" "$HOME/.claude.json.backup" \
         "$HOME/.cache/claude" "$HOME/.local/state/claude"; do
  [[ -e $p || -L $p ]] && { rm -rf -- "$p" && say "removed $p" || bad "could not remove $p"; }
done

# 4. GitHub access used to clone this repo: no token may stay on the PC.
for p in "$HOME/.git-credentials" "$HOME/.config/git/credentials"; do
  [[ -e $p ]] && { rm -f -- "$p" && say "removed $p" || bad "could not remove $p"; }
done
helper=$(git config --global credential.helper 2>/dev/null || true)
[[ -z $helper ]] || say "NOTE: git credential.helper is '$helper'; check it holds no GitHub token"
here=$(cd "$(dirname "$0")" && pwd)
if [[ -d $here/.git ]]; then
  url=$(git -C "$here" remote get-url origin 2>/dev/null || true)
  if [[ $url =~ (ghp_|github_pat_|gho_)|://[^/@]+:[^/@]+@ ]]; then
    git -C "$here" remote set-url origin "https://github.com/dagmarfraser/stimpc-setup.git" && say "token removed from git remote URL" || bad "git remote URL still holds a token"
  fi
fi
grep -rlsE 'ghp_|github_pat_|gho_' "$HOME/.gitconfig" "$HOME/.config/git" "$here/.git/config" 2>/dev/null && bad "a GitHub token is still stored in the file(s) above"

# 5. Verify nothing is left.
hash -r
command -v claude >/dev/null && bad "a 'claude' command is still on PATH: $(command -v claude) (other install or alias?)"
left=$(find "$HOME" -maxdepth 4 \( -name '.credentials.json' -path '*claude*' -o -name '.claude' -o -name '.claude.json' \) 2>/dev/null)
[[ -z $left ]] || bad "Claude files still present: $left"
if ((fail)); then say "NOT CLEAN: $fail problem(s) above"; exit 1; fi
say "CLEAN: Claude Code signed out and removed for $USER"
say "Also: revoke the read-only GitHub token at https://github.com/settings/personal-access-tokens (it cannot be revoked from here)."
