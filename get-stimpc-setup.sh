#!/usr/bin/env bash
# get-stimpc-setup.sh - clone the private stimpc-setup repo onto a fresh Ubuntu PC.
# The token is typed (hidden), used for this one clone, and never written to disk.
# Usage: bash get-stimpc-setup.sh [destination]   (default ~/stimpc-setup)
set -euo pipefail
DEST=${1:-$HOME/stimpc-setup}
REPO=https://github.com/dagmarfraser/stimpc-setup.git
[[ ! -e $DEST ]] || { echo "FAIL: $DEST already exists (to update: cd $DEST && git pull)" >&2; exit 1; }
if ! command -v git >/dev/null; then sudo apt-get update && sudo apt-get install -y git; fi
read -rsp "Read-only GitHub token for dagmarfraser/stimpc-setup: " T; echo
[[ $T =~ ^(github_pat_|ghp_)[A-Za-z0-9_]+$ ]] || { echo "FAIL: that does not look like a GitHub token" >&2; exit 1; }
B=$(printf 'x-access-token:%s' "$T" | base64 -w0)
# -c settings apply to this command only; nothing is saved in .git/config or a credential store
git -c credential.helper= -c "http.https://github.com/.extraheader=Authorization: Basic $B" clone "$REPO" "$DEST"
unset T B
if grep -rqsE 'github_pat_|ghp_|extraheader' "$DEST/.git/config" "$HOME/.gitconfig" "$HOME/.git-credentials"; then
  echo "FAIL: a token was stored somewhere; run $DEST/claude-remove.sh" >&2; exit 1
fi
echo "OK: cloned to $DEST, no token stored."
echo "Next: cd $DEST && nano config.env && ./setup.sh    (README.md has the details)"
echo "Then delete the token at https://github.com/settings/personal-access-tokens"
